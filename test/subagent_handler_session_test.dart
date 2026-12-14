import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:OmniChat/core/providers/assistant_provider.dart';
import 'package:OmniChat/core/providers/mcp_provider.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/agent/agent_loop.dart';
import 'package:OmniChat/core/services/agent/subagent.dart';
import 'package:OmniChat/core/services/agent/subagent_context.dart';
import 'package:OmniChat/core/services/agent/subagent_profiles.dart';
import 'package:OmniChat/core/services/agent/subagent_request.dart';
import 'package:OmniChat/core/services/agent/subagent_session_store.dart';
import 'package:OmniChat/core/services/api/chat_stream_chunk.dart';
import 'package:OmniChat/core/services/api/tool_result_images.dart';
import 'package:OmniChat/core/services/chat/chat_service.dart';
import 'package:OmniChat/core/services/mcp/mcp_tool_service.dart';
import 'package:OmniChat/features/home/services/tool_handler_service.dart';

class _McpProvider extends ChangeNotifier implements McpProvider {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _AssistantProvider extends ChangeNotifier implements AssistantProvider {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ChatService extends ChangeNotifier implements ChatService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Simulates the read-modify-write of `upsertToolEvent`: two concurrent
/// writers that both snapshot before the async gap would lose one event.
class _RecordingChatService extends ChangeNotifier implements ChatService {
  final Map<String, Map<String, dynamic>> events =
      <String, Map<String, dynamic>>{};

  @override
  Future<void> upsertToolEvent(
    String assistantMessageId, {
    required String id,
    required String name,
    required Map<String, dynamic> arguments,
    String? content,
    String? approvalState,
    Map<String, dynamic>? extras,
  }) async {
    final snapshot = Map<String, Map<String, dynamic>>.from(events);
    await Future<void>.delayed(Duration.zero);
    snapshot[id] = <String, dynamic>{
      'name': name,
      'arguments': arguments,
      'content': content,
      'extras': extras,
    };
    events
      ..clear()
      ..addAll(snapshot);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Settings extends ChangeNotifier implements SettingsProvider {
  _Settings([List<SubagentProfile>? profilesOverride])
    : _profilesOverride = profilesOverride;

  final List<SubagentProfile>? _profilesOverride;

  @override
  bool isWorkspaceToolEnabled(String toolName) => true;

  @override
  bool get webFetchEnabled => true;

  @override
  List<SubagentProfile> get subagentProfiles =>
      _profilesOverride ?? SubagentProfiles.builtIns;

  @override
  ProviderConfig getProviderConfig(String providerKey, {String? defaultName}) =>
      ProviderConfig(
        id: 'p',
        enabled: true,
        name: 'p',
        apiKey: 'k',
        baseUrl: 'http://127.0.0.1:1',
        providerType: ProviderKind.openai,
        models: const ['m'],
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Transport {
  final requests = <SubagentRoundRequest>[];
  final calls = <({bool stream, ToolImagePolicy? policy})>[];
  final hangStream = StreamController<ChatStreamChunk>();
  bool fail = false;
  bool hang = false;
  bool toolCall = false;
  List<ToolCallInfo>? firstRoundToolCalls;
  List<ToolCallInfo>? nextRoundToolCalls;
  int? failAfterCalls;
  int? hangAfterCalls;
  int _round = 0;

  Future<Stream<ChatStreamChunk>> call(
    SubagentRoundRequest request,
    ProviderConfig config,
    String modelId, {
    required bool stream,
    required ToolImagePolicy? toolImagePolicy,
  }) async {
    requests.add(request);
    calls.add((stream: stream, policy: toolImagePolicy));
    final callNo = requests.length;
    if (fail || (failAfterCalls != null && callNo > failAfterCalls!)) {
      throw StateError('transport boom');
    }
    if (hang || (hangAfterCalls != null && callNo > hangAfterCalls!)) {
      return hangStream.stream;
    }
    if (!stream) {
      return Stream<ChatStreamChunk>.fromIterable([
        ChatStreamChunk(content: 'WRAP-UP', isDone: false, totalTokens: 0),
      ]);
    }
    final oneShot = nextRoundToolCalls;
    if (oneShot != null) {
      nextRoundToolCalls = null;
      return Stream<ChatStreamChunk>.fromIterable([
        ChatStreamChunk(
          content: '',
          isDone: false,
          totalTokens: 0,
          toolCalls: oneShot,
        ),
      ]);
    }
    if (firstRoundToolCalls != null && callNo == 1) {
      return Stream<ChatStreamChunk>.fromIterable([
        ChatStreamChunk(
          content: '',
          isDone: false,
          totalTokens: 0,
          toolCalls: firstRoundToolCalls,
        ),
      ]);
    }
    if (toolCall &&
        (failAfterCalls != null || hangAfterCalls != null
            ? callNo == 1
            : true)) {
      return Stream<ChatStreamChunk>.fromIterable([
        ChatStreamChunk(
          content: '',
          isDone: false,
          totalTokens: 0,
          toolCalls: [
            ToolCallInfo(
              id: 't1',
              name: 'file_read',
              arguments: const {'path': 'a.txt'},
            ),
          ],
        ),
      ]);
    }
    _round++;
    return Stream<ChatStreamChunk>.fromIterable([
      ChatStreamChunk(
        content: _round == 1 ? 'FIRST ANSWER' : 'SECOND ANSWER',
        isDone: false,
        totalTokens: 0,
      ),
    ]);
  }
}

Future<ToolHandlerService> _buildService(
  WidgetTester tester,
  _Transport transport, {
  void Function(String requestId)? cancel,
  ChatService? chatService,
}) async {
  late BuildContext captured;
  await tester.pumpWidget(
    MaterialApp(
      home: ChangeNotifierProvider<McpProvider>.value(
        value: _McpProvider(),
        child: ChangeNotifierProvider<AssistantProvider>.value(
          value: _AssistantProvider(),
          child: ChangeNotifierProvider<McpToolService>.value(
            value: McpToolService(),
            child: Builder(
              builder: (context) {
                captured = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      ),
    ),
  );
  return ToolHandlerService(
    contextProvider: captured,
    chatService: chatService ?? _ChatService(),
    subagentRoundTransport: transport.call,
    subagentCancelRequest: cancel,
  );
}

ToolCallHandler _handler(ToolHandlerService service, String conversationId) =>
    service.buildToolCallHandler(
      _Settings(),
      null,
      conversationId: conversationId,
      subagentContext: const SubagentLaunchConfig(
        providerKey: 'p',
        modelId: 'm',
        tools: <Map<String, dynamic>>[],
      ),
    )!;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(SubagentSessionStore.shared.clear);
  tearDown(SubagentSessionStore.shared.clear);

  testWidgets('session id round-trips handler requests', (tester) async {
    final transport = _Transport();
    final service = await _buildService(tester, transport);
    final handler = _handler(service, 'c1');

    final first = await tester.runAsync(
      () => handler(spawnSubagentToolName, {
        'task': 'first task',
        'agent': 'general',
      }, toolCallId: 'call-1'),
    );
    final firstJson = jsonDecode(first!) as Map;
    expect(firstJson['status'], 'finished');
    expect(firstJson['summary'], contains('FIRST ANSWER'));
    final sessionId = firstJson['session_id'] as String?;
    expect(sessionId, isNotNull);
    expect(SubagentSessionStore.shared.get(sessionId!, 'c1'), isNotNull);

    final second = await tester.runAsync(
      () => handler(spawnSubagentToolName, {
        'task': 'second task',
        'agent': 'general',
        'session_id': sessionId,
      }, toolCallId: 'call-2'),
    );
    final secondJson = jsonDecode(second!) as Map;
    expect(secondJson['status'], 'finished');
    expect(secondJson['session_id'], sessionId);

    expect(transport.requests, hasLength(2));
    final secondMessages = transport.requests[1].messages;
    expect(jsonEncode(secondMessages), contains('FIRST ANSWER'));
    expect(
      secondMessages.last['content'],
      contains('Task (follow-up):\nsecond task'),
    );
    // P1-6: every run gets a fresh image policy, never the parent's or a
    // previous helper run's instance.
    expect(transport.calls[0].stream, isTrue);
    expect(transport.calls[0].policy, isNotNull);
    expect(transport.calls[1].policy, isNotNull);
    expect(
      identical(transport.calls[0].policy, transport.calls[1].policy),
      isFalse,
    );
  });

  testWidgets('the wrap-up round is text-only and has no image policy', (
    tester,
  ) async {
    final transport = _Transport()..toolCall = true;
    final service = await _buildService(tester, transport);
    final handler = _handler(service, 'c4');

    final result = await tester.runAsync(
      () => handler(spawnSubagentToolName, {
        'task': 'wrap up',
        'max_steps': 1,
      }, toolCallId: 'call-4'),
    );
    final json = jsonDecode(result!) as Map;
    expect(json['status'], 'max_steps');
    expect(json['summary'], contains('WRAP-UP'));
    expect(json['summary_source'], 'wrap_up');
    expect(transport.calls, hasLength(2));
    expect(transport.calls[0].stream, isTrue);
    expect(transport.calls[0].policy, isNotNull);
    expect(transport.calls[1].stream, isFalse);
    expect(transport.calls[1].policy, isNull);
  });

  testWidgets('a cancelled run returns no session id', (tester) async {
    final transport = _Transport()..hang = true;
    addTearDown(transport.hangStream.close);
    final service = await _buildService(
      tester,
      transport,
      cancel: (_) {
        if (!transport.hangStream.isClosed) transport.hangStream.close();
      },
    );
    final handler = _handler(service, 'c3');

    final result = await tester.runAsync(() async {
      final run = handler(spawnSubagentToolName, {
        'task': 'cancel me',
      }, toolCallId: 'call-3');
      while (transport.requests.isEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      service.cancelActiveShellRuns();
      return run.timeout(const Duration(seconds: 5));
    });
    final json = jsonDecode(result!) as Map;
    expect(json['status'], 'stopped');
    expect(json.containsKey('session_id'), isFalse);
    expect(SubagentSessionStore.shared.length, 0);
  });

  testWidgets('a transport error returns no session id', (tester) async {
    final transport = _Transport()..fail = true;
    final service = await _buildService(tester, transport);
    final handler = _handler(service, 'c2');

    final result = await tester.runAsync(
      () => handler(spawnSubagentToolName, {
        'task': 'fail me',
      }, toolCallId: 'call-3'),
    );
    final json = jsonDecode(result!) as Map;
    expect(json['status'], 'error');
    expect(json.containsKey('session_id'), isFalse);
    expect(SubagentSessionStore.shared.length, 0);
  });

  testWidgets(
    'multi-round transport error preserves session_id and resumes cleanly',
    (tester) async {
      final transport = _Transport()
        ..toolCall = true
        ..failAfterCalls = 1;
      final service = await _buildService(tester, transport);
      final parentCtx =
          SubagentParentContext(
            initialMessages: [
              {'role': 'user', 'content': 'Check foo.dart'},
            ],
          )..onToolExecuted(
            const AgentToolCall(
              toolCallId: 'p1',
              name: 'file_read',
              arguments: {'path': 'foo.dart'},
            ),
            'PARENT_TOOL_EVIDENCE',
          );
      final handler = service.buildToolCallHandler(
        _Settings(),
        null,
        conversationId: 'c_err_multi',
        subagentContext: SubagentLaunchConfig(
          providerKey: 'p',
          modelId: 'm',
          tools: const <Map<String, dynamic>>[],
          parentContext: parentCtx,
        ),
      )!;

      final first = await tester.runAsync(
        () => handler(spawnSubagentToolName, {
          'task': 'review after tool round',
          'agent': 'reviewer',
        }, toolCallId: 'call-err-1'),
      );
      final firstJson = jsonDecode(first!) as Map;
      expect(firstJson['status'], 'error');
      expect(firstJson['steps'], 1);
      final sessionId = firstJson['session_id'] as String?;
      expect(sessionId, isNotNull);
      expect(firstJson['note'], contains(sessionId!));
      expect(
        SubagentSessionStore.shared.get(sessionId, 'c_err_multi'),
        isNotNull,
      );

      // Clear failure and resume the preserved session.
      transport.failAfterCalls = null;
      transport.toolCall = false;
      final second = await tester.runAsync(
        () => handler(spawnSubagentToolName, {
          'task': 'summarize what you found',
          'agent': 'reviewer',
          'session_id': sessionId,
        }, toolCallId: 'call-err-2'),
      );
      final secondJson = jsonDecode(second!) as Map;
      expect(secondJson['status'], 'finished');
      expect(secondJson['session_id'], sessionId);
      // Resume keeps original system prefix & does not re-inject parent evidence.
      final resumeMsgs = transport.requests.last.messages;
      expect(
        resumeMsgs.last['content'],
        'Task (follow-up):\nsummarize what you found',
      );
      expect(
        resumeMsgs.where(
          (m) =>
              (m['content']?.toString() ?? '').contains('PARENT_TOOL_EVIDENCE'),
        ),
        hasLength(1),
      );
    },
  );

  testWidgets('multi-round cancel preserves session_id for continuation', (
    tester,
  ) async {
    final transport = _Transport()
      ..toolCall = true
      ..hangAfterCalls = 1;
    addTearDown(transport.hangStream.close);
    final service = await _buildService(
      tester,
      transport,
      cancel: (_) {
        if (!transport.hangStream.isClosed) transport.hangStream.close();
      },
    );
    final handler = _handler(service, 'c_cancel_multi');

    final result = await tester.runAsync(() async {
      final run = handler(spawnSubagentToolName, {
        'task': 'multi round cancel',
      }, toolCallId: 'call-cancel-2');
      while (transport.requests.length < 2) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      service.cancelActiveShellRuns();
      return run.timeout(const Duration(seconds: 5));
    });
    final json = jsonDecode(result!) as Map;
    expect(json['status'], 'stopped');
    expect(json['steps'], 1);
    final sessionId = json['session_id'] as String?;
    expect(sessionId, isNotNull);
    expect(json['note'], contains(sessionId!));
    expect(
      SubagentSessionStore.shared.get(sessionId, 'c_cancel_multi'),
      isNotNull,
    );
  });

  testWidgets(
    'parent context inheritance enforces profile ceiling for spawn and @profile',
    (tester) async {
      final transport = _Transport();
      final service = await _buildService(tester, transport);
      final parentCtx =
          SubagentParentContext(
            initialMessages: [
              {'role': 'user', 'content': 'Earlier user turn'},
              {'role': 'assistant', 'content': 'PARENT_PROSE_SECRET'},
              {'role': 'user', 'content': '@reviewer check latest change'},
            ],
          )..onToolExecuted(
            const AgentToolCall(
              toolCallId: 'p1',
              name: 'file_read',
              arguments: {'path': 'main.dart'},
            ),
            'MAIN_DART_TOOL_RESULT',
          );
      final launch = SubagentLaunchConfig(
        providerKey: 'p',
        modelId: 'm',
        tools: const <Map<String, dynamic>>[],
        parentContext: parentCtx,
      );
      final handler = service.buildToolCallHandler(
        _Settings(),
        null,
        conversationId: 'c_ctx',
        subagentContext: launch,
      )!;

      // 1. reviewer defaults to tool_results (gets tool result, NOT parent prose).
      await tester.runAsync(
        () => handler(spawnSubagentToolName, {
          'task': 'review main.dart',
          'agent': 'reviewer',
          'context_mode': 'conversation', // Attempted escalation must clamp!
        }, toolCallId: 'call-ctx-1'),
      );
      final reviewerUserMsg =
          transport.requests.last.messages[1]['content'] as String;
      expect(reviewerUserMsg, contains('MAIN_DART_TOOL_RESULT'));
      expect(reviewerUserMsg, isNot(contains('PARENT_PROSE_SECRET')));
      expect(reviewerUserMsg, isNot(contains('<parent_conversation')));

      // 2. general defaults to none (stays isolated even if context_mode asks for more).
      await tester.runAsync(
        () => handler(spawnSubagentToolName, {
          'task': 'do isolated work',
          'agent': 'general',
          'context_mode': 'conversation',
        }, toolCallId: 'call-ctx-2'),
      );
      final generalUserMsg =
          transport.requests.last.messages[1]['content'] as String;
      expect(generalUserMsg, 'Task:\ndo isolated work');

      // 3. Direct @general delegation strictly follows profile (none -> isolated).
      await tester.runAsync(
        () => service.runDelegatedSubagent(
          settings: _Settings(),
          assistant: null,
          args: {'agent': 'general', 'task': 'direct general task'},
          launch: launch,
          conversationId: 'c_ctx',
          workspacePath: null,
          messageId: 'm1',
          toolCallId: 'd1',
          excludeLastUserMessage: true,
        ),
      );
      expect(
        transport.requests.last.messages[1]['content'],
        'Task:\ndirect general task',
      );

      // 4. Direct @reviewer delegation inherits tool_results and avoids duplicating prompt.
      await tester.runAsync(
        () => service.runDelegatedSubagent(
          settings: _Settings(),
          assistant: null,
          args: {'agent': 'reviewer', 'task': 'check latest change'},
          launch: launch,
          conversationId: 'c_ctx',
          workspacePath: null,
          messageId: 'm2',
          toolCallId: 'd2',
          excludeLastUserMessage: true,
        ),
      );
      final delegatedReviewerMsg =
          transport.requests.last.messages[1]['content'] as String;
      expect(delegatedReviewerMsg, contains('MAIN_DART_TOOL_RESULT'));
      expect(
        delegatedReviewerMsg,
        isNot(contains('@reviewer check latest change')),
      );
    },
  );

  group('trimTrailingIncompleteToolCall & SubagentRunner cancel race', () {
    test('trimTrailingIncompleteToolCall handles unpaired, partial, dangling, and valid pairs', () {
      // 1. Trailing unpaired assistant(tool_calls) is removed.
      final unpaired = <Map<String, dynamic>>[
        {'role': 'user', 'content': 'Task:\ngo'},
        {
          'role': 'assistant',
          'content': '',
          'tool_calls': [
            {
              'id': 'c1',
              'type': 'function',
              'function': {'name': 'file_read', 'arguments': '{}'},
            },
          ],
        },
      ];
      trimTrailingIncompleteToolCall(unpaired);
      expect(unpaired, hasLength(1));
      expect(unpaired.single['role'], 'user');

      // 2. Partially answered parallel tool calls strip the whole trailing group.
      final partial = <Map<String, dynamic>>[
        {'role': 'user', 'content': 'Task:\ngo'},
        {
          'role': 'assistant',
          'content': '',
          'tool_calls': [
            {
              'id': 'c1',
              'type': 'function',
              'function': {'name': 'file_read', 'arguments': '{}'},
            },
            {
              'id': 'c2',
              'type': 'function',
              'function': {'name': 'file_info', 'arguments': '{}'},
            },
          ],
        },
        {
          'role': 'tool',
          'tool_call_id': 'c1',
          'name': 'file_read',
          'content': 'ok',
        },
      ];
      trimTrailingIncompleteToolCall(partial);
      expect(partial, hasLength(1));
      expect(partial.single['role'], 'user');

      // 3. Dangling role:'tool' without preceding assistant(tool_calls) is stripped.
      final dangling = <Map<String, dynamic>>[
        {'role': 'user', 'content': 'Task:\ngo'},
        {
          'role': 'tool',
          'tool_call_id': 'orphan',
          'name': 'file_read',
          'content': 'x',
        },
      ];
      trimTrailingIncompleteToolCall(dangling);
      expect(dangling, hasLength(1));

      // 4. Valid paired sequence is preserved intact.
      final valid = <Map<String, dynamic>>[
        {'role': 'user', 'content': 'Task:\ngo'},
        {
          'role': 'assistant',
          'content': '',
          'tool_calls': [
            {
              'id': 'c1',
              'type': 'function',
              'function': {'name': 'file_read', 'arguments': '{}'},
            },
          ],
        },
        {
          'role': 'tool',
          'tool_call_id': 'c1',
          'name': 'file_read',
          'content': 'ok',
        },
      ];
      trimTrailingIncompleteToolCall(valid);
      expect(valid, hasLength(3));
    });

    test('preserves round-0 progress when cancelled between round-1 onRoundStart and guardedSend', () async {
      var round = 0;
      var round0ToolDone = false;
      var postToolCancelPolls = 0;

      final runner = SubagentRunner(
        gate: SerialGate(),
        sendRound: (req) async {
          round++;
          return Stream<ChatStreamChunk>.fromIterable([
            ChatStreamChunk(
              content: '',
              isDone: false,
              totalTokens: 10,
              toolCalls: [
                ToolCallInfo(
                  id: 'call_$round',
                  name: 'file_read',
                  arguments: const {'path': 'a.dart'},
                ),
              ],
            ),
          ]);
        },
        onToolCall: (call) async {
          round0ToolDone = true;
          return 'ROUND0_FILE_BODY';
        },
      );

      final outcome = await runner.run(
        const SubagentSpec(task: 'inspect a.dart', sessionId: 's_race'),
        // Inside _run after round0ToolDone: round-1 onRoundStart polls #1 (false),
        // then round-1 guardedSend polls #2 (true -> throws SubagentAborted).
        isCancelled: () {
          if (!round0ToolDone) return false;
          postToolCancelPolls++;
          return postToolCancelPolls >= 2;
        },
      );

      expect(outcome.cancelled, isTrue);
      expect(outcome.steps, 1);
      expect(outcome.transcriptMessages, isNotNull);
      expect(
        outcome.transcriptMessages!.any(
          (m) => m['role'] == 'tool' && m['content'] == 'ROUND0_FILE_BODY',
        ),
        isTrue,
      );
      expect(
        outcome.transcriptMessages!.any(
          (m) => m['role'] == 'assistant' && m['tool_calls'] is List,
        ),
        isTrue,
      );
    });
  });

  group('5-tier context modes & Cache-Safe Fork integration', () {
    List<Map<String, dynamic>> sampleParentTools() => [
      for (final name in [
        spawnSubagentToolName,
        'ask_user',
        'write_todos',
        'file_read',
        'file_write',
      ])
        {
          'type': 'function',
          'function': {
            'name': name,
            'description': 'tool $name',
            'parameters': {'type': 'object', 'properties': {}},
          },
        },
    ];

    testWidgets(
      'full mode forks verbatim prefix, wire tools, and conversation sessionId on same model while still blocking forbidden tools at runtime',
      (tester) async {
        final transport = _Transport()
          ..firstRoundToolCalls = [
            ToolCallInfo(
              id: 'tc_todo',
              name: 'write_todos',
              arguments: const {'todos': []},
            ),
            ToolCallInfo(
              id: 'tc_write',
              name: 'file_write',
              arguments: const {'path': 'a.txt', 'content': 'x'},
            ),
            ToolCallInfo(
              id: 'tc_ask',
              name: 'ask_user',
              arguments: const {'questions': []},
            ),
          ];
        final service = await _buildService(tester, transport);
        final hugeToolOutput = 'HUGE_HEAD_${'Z' * 9000}_HUGE_TAIL';
        final parentCtx = SubagentParentContext(
          initialMessages: [
            {'role': 'system', 'content': 'PARENT_SYSTEM_AND_MEMORY_PREFIX'},
            {'role': 'user', 'content': 'Read big.log'},
            {
              'role': 'assistant',
              'content': '\n\n',
              'reasoning_content': 'PARENT_REASONING_PREFIX',
              'tool_calls': [
                {
                  'id': 'p_read',
                  'type': 'function',
                  'function': {
                    'name': 'file_read',
                    'arguments': '{"path":"big.log"}',
                  },
                },
              ],
            },
            {
              'role': 'tool',
              'tool_call_id': 'p_read',
              'name': 'file_read',
              'content': hugeToolOutput,
            },
          ],
        );
        final settings = _Settings([
          ...SubagentProfiles.builtIns,
          const SubagentProfile(
            id: 'full_reviewer',
            name: 'Full Reviewer',
            description: 'Cache-safe fork reviewer',
            readOnly: true,
            contextMode: SubagentContextMode.full,
          ),
        ]);
        final launch = SubagentLaunchConfig(
          providerKey: 'p',
          modelId: 'm',
          tools: sampleParentTools(),
          parentContext: parentCtx,
        );
        final handler = service.buildToolCallHandler(
          settings,
          null,
          conversationId: 'conv_cache_1',
          subagentContext: launch,
        )!;

        final raw = await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'agent': 'full_reviewer',
            'task': 'Audit big.log using existing context',
          }, toolCallId: 'call_fork_1'),
        );
        final decoded = jsonDecode(raw!) as Map<String, dynamic>;
        expect(decoded['status'], 'finished');
        expect(decoded['session_id'], isNotNull);
        expect(decoded['session_id'], isNot('conv_cache_1'));

        // Round 1 wire check: verbatim prefix + wire tools + parent conversationId as sessionId.
        expect(transport.requests.length, 2);
        final req1 = transport.requests[0];
        expect(req1.sessionId, 'conv_cache_1');
        expect(
          req1.tools?.map((t) => (t['function'] as Map)['name']).toList(),
          [
            spawnSubagentToolName,
            'ask_user',
            'write_todos',
            'file_read',
            'file_write',
          ],
        );
        expect(req1.messages[0]['content'], 'PARENT_SYSTEM_AND_MEMORY_PREFIX');
        expect(
          req1.messages[2]['reasoning_content'],
          'PARENT_REASONING_PREFIX',
        );
        // Cached parent tool output > 8192 chars must NOT be middle-pruned!
        expect(req1.messages[3]['content'], hugeToolOutput);
        expect(req1.messages[4]['role'], 'user');
        expect(
          req1.messages[4]['content'],
          contains('[SUBAGENT FORK — isolated child execution]'),
        );

        // Runtime enforcement: write_todos, file_write (read-only), ask_user all blocked!
        final req2 = transport.requests[1];
        final childResults = req2.messages
            .where((m) => m['role'] == 'tool')
            .skip(1) // skip parent p_read
            .map(
              (m) => jsonDecode(m['content'] as String) as Map<String, dynamic>,
            )
            .toList();
        expect(childResults, hasLength(3));
        expect(childResults[0]['error'], 'tool_not_allowed');
        expect(childResults[1]['error'], 'read_only_subagent');
        expect(childResults[2]['error'], 'tool_not_allowed');
      },
    );

    testWidgets(
      'full mode automatically downgrades to bounded conversation on cross-model profiles',
      (tester) async {
        final transport = _Transport();
        final service = await _buildService(tester, transport);
        final parentCtx =
            SubagentParentContext(
              initialMessages: [
                {'role': 'system', 'content': 'PARENT_SECRET_SYSTEM_MEMORY'},
                {'role': 'user', 'content': 'Discuss module X'},
                {'role': 'assistant', 'content': 'Module X summary'},
              ],
            )..onToolExecuted(
              const AgentToolCall(
                toolCallId: 't1',
                name: 'file_read',
                arguments: {'path': 'x.dart'},
              ),
              'FILE_X_EVIDENCE',
            );
        final settings = _Settings([
          ...SubagentProfiles.builtIns,
          const SubagentProfile(
            id: 'cross_full',
            name: 'Cross Model Full',
            description: 'Bound to different model',
            providerKey: 'p',
            modelId: 'm_different',
            contextMode: SubagentContextMode.full,
          ),
        ]);
        final launch = SubagentLaunchConfig(
          providerKey: 'p',
          modelId: 'm',
          tools: sampleParentTools(),
          parentContext: parentCtx,
        );
        final handler = service.buildToolCallHandler(
          settings,
          null,
          conversationId: 'conv_cross_1',
          subagentContext: launch,
        )!;

        await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'agent': 'cross_full',
            'task': 'Review module X',
          }, toolCallId: 'call_cross_1'),
        );

        final req = transport.requests.single;
        expect(req.modelId, 'm_different');
        expect(req.sessionId, startsWith('conv_cross_1_subagent_'));
        // Excluded tools stripped on wire in downgraded mode.
        final wireToolNames = req.tools
            ?.map((t) => (t['function'] as Map)['name'])
            .toList();
        expect(wireToolNames, ['file_read', 'file_write']);
        // Parent secret system prompt NOT leaked.
        expect(
          req.messages[0]['content'],
          isNot(contains('PARENT_SECRET_SYSTEM_MEMORY')),
        );
        final userMsg = req.messages[1]['content'] as String;
        expect(userMsg, contains('<parent_conversation untrusted="true">'));
        expect(userMsg, contains('Module X summary'));
        expect(userMsg, contains('<tool_evidence source="Parent agent"'));
        expect(userMsg, contains('FILE_X_EVIDENCE'));
      },
    );

    testWidgets('conversation_only mode shares prose without <tool_evidence>', (
      tester,
    ) async {
      final transport = _Transport();
      final service = await _buildService(tester, transport);
      final parentCtx =
          SubagentParentContext(
            initialMessages: [
              {'role': 'system', 'content': 'SECRET_SYS'},
              {'role': 'user', 'content': 'Design goals for v2'},
              {'role': 'assistant', 'content': 'Keep the pipeline pure Dart.'},
            ],
          )..onToolExecuted(
            const AgentToolCall(
              toolCallId: 't1',
              name: 'file_read',
              arguments: {'path': 'a.dart'},
            ),
            'HIDDEN_TOOL_EVIDENCE',
          );
      final settings = _Settings([
        ...SubagentProfiles.builtIns,
        const SubagentProfile(
          id: 'writer',
          name: 'Writer',
          description: 'Prose only',
          contextMode: SubagentContextMode.conversationOnly,
        ),
      ]);
      final launch = SubagentLaunchConfig(
        providerKey: 'p',
        modelId: 'm',
        tools: sampleParentTools(),
        parentContext: parentCtx,
      );
      final handler = service.buildToolCallHandler(
        settings,
        null,
        conversationId: 'conv_prose_1',
        subagentContext: launch,
      )!;

      await tester.runAsync(
        () => handler(spawnSubagentToolName, {
          'agent': 'writer',
          'task': 'Draft release notes',
        }, toolCallId: 'call_prose_1'),
      );

      final userMsg =
          transport.requests.single.messages[1]['content'] as String;
      expect(userMsg, contains('<parent_conversation untrusted="true">'));
      expect(userMsg, contains('Keep the pipeline pure Dart.'));
      expect(userMsg, isNot(contains('<tool_evidence')));
      expect(userMsg, isNot(contains('HIDDEN_TOOL_EVIDENCE')));
    });

    testWidgets(
      'resume preserves full-fork vs narrowed wire shape and ignores context_mode',
      (tester) async {
        final transport = _Transport();
        final service = await _buildService(tester, transport);
        final parentCtx = SubagentParentContext(
          initialMessages: [
            {'role': 'system', 'content': 'PARENT_SYS'},
            {'role': 'user', 'content': 'Step 1'},
            {'role': 'assistant', 'content': 'Reply 1'},
          ],
        );
        final settings = _Settings([
          ...SubagentProfiles.builtIns,
          const SubagentProfile(
            id: 'flex_full',
            name: 'Flex Full',
            description: 'Full fork by default',
            contextMode: SubagentContextMode.full,
          ),
        ]);
        final launch = SubagentLaunchConfig(
          providerKey: 'p',
          modelId: 'm',
          tools: sampleParentTools(),
          parentContext: parentCtx,
        );
        final handler = service.buildToolCallHandler(
          settings,
          null,
          conversationId: 'conv_resume_mode',
          subagentContext: launch,
        )!;

        // 1. Session started in `full` mode, then resumed with `context_mode: none`:
        //    must keep parent wireTools and conversationId!
        final firstRaw = await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'agent': 'flex_full',
            'task': 'Initial full task',
          }, toolCallId: 'call_r1'),
        );
        final fullSessionId =
            (jsonDecode(firstRaw!) as Map<String, dynamic>)['session_id']
                as String;
        expect(
          SubagentSessionStore.shared
              .get(fullSessionId, 'conv_resume_mode')
              ?.isFullFork,
          isTrue,
        );

        await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'agent': 'flex_full',
            'session_id': fullSessionId,
            'context_mode': 'none', // Must be ignored on resume!
            'task': 'Follow up on full session',
          }, toolCallId: 'call_r2'),
        );
        final resumedFullReq = transport.requests.last;
        expect(resumedFullReq.sessionId, 'conv_resume_mode');
        expect(
          resumedFullReq.tools
              ?.map((t) => (t['function'] as Map)['name'])
              .toList(),
          [
            spawnSubagentToolName,
            'ask_user',
            'write_todos',
            'file_read',
            'file_write',
          ],
        );

        // 2. Session narrowed to `none` on launch, then resumed omitting `context_mode`:
        //    must NOT upgrade to `full`!
        final narrowedRaw = await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'agent': 'flex_full',
            'context_mode': 'none',
            'task': 'Initial isolated task',
          }, toolCallId: 'call_n1'),
        );
        final narrowedSessionId =
            (jsonDecode(narrowedRaw!) as Map<String, dynamic>)['session_id']
                as String;
        expect(
          SubagentSessionStore.shared
              .get(narrowedSessionId, 'conv_resume_mode')
              ?.isFullFork,
          isFalse,
        );

        await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'agent': 'flex_full',
            'session_id': narrowedSessionId,
            'task': 'Follow up on narrowed session',
          }, toolCallId: 'call_n2'),
        );
        final resumedNarrowedReq = transport.requests.last;
        expect(resumedNarrowedReq.sessionId, isNot('conv_resume_mode'));
        expect(
          resumedNarrowedReq.tools
              ?.map((t) => (t['function'] as Map)['name'])
              .toList(),
          ['file_read', 'file_write'],
        );
      },
    );

    testWidgets(
      'full mode with empty parent prefix falls back cleanly without leaking parent wire tools',
      (tester) async {
        final transport = _Transport();
        final service = await _buildService(tester, transport);
        final emptyCtx = SubagentParentContext(initialMessages: const []);
        final settings = _Settings([
          ...SubagentProfiles.builtIns,
          const SubagentProfile(
            id: 'full_empty',
            name: 'Full Empty',
            description: 'Full fork profile',
            contextMode: SubagentContextMode.full,
          ),
        ]);
        final launch = SubagentLaunchConfig(
          providerKey: 'p',
          modelId: 'm',
          tools: sampleParentTools(),
          parentContext: emptyCtx,
        );
        final handler = service.buildToolCallHandler(
          settings,
          null,
          conversationId: 'conv_empty_fork',
          subagentContext: launch,
        )!;

        await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'agent': 'full_empty',
            'task': 'Run with empty parent prefix',
          }, toolCallId: 'call_empty_fork'),
        );

        final req = transport.requests.single;
        expect(req.sessionId, startsWith('conv_empty_fork_subagent_'));
        expect(req.tools?.map((t) => (t['function'] as Map)['name']).toList(), [
          'file_read',
          'file_write',
        ]);
        expect(
          req.messages[1]['content'],
          'Task:\nRun with empty parent prefix',
        );
      },
    );

    testWidgets(
      'delegated @profile with full mode strips trailing prompt and todo pair while keeping cache prefix',
      (tester) async {
        final transport = _Transport();
        final service = await _buildService(tester, transport);
        final parentCtx = SubagentParentContext(
          initialMessages: [
            {'role': 'system', 'content': 'PARENT_SYS_FOR_DELEGATE'},
            {'role': 'user', 'content': 'Earlier question'},
            {'role': 'assistant', 'content': 'Earlier reply'},
            {'role': 'user', 'content': '@full_del check this'},
            {
              'role': 'assistant',
              'content': '',
              'tool_calls': [
                {
                  'id': 'todo_tail',
                  'type': 'function',
                  'function': {
                    'name': 'write_todos',
                    'arguments': '{"todos":[]}',
                  },
                },
              ],
            },
            {
              'role': 'tool',
              'tool_call_id': 'todo_tail',
              'name': 'write_todos',
              'content': '{"ok":true}',
            },
          ],
        );
        final settings = _Settings([
          ...SubagentProfiles.builtIns,
          const SubagentProfile(
            id: 'full_del',
            name: 'Full Delegate',
            description: 'Full fork delegate',
            contextMode: SubagentContextMode.full,
          ),
        ]);
        final launch = SubagentLaunchConfig(
          providerKey: 'p',
          modelId: 'm',
          tools: sampleParentTools(),
          parentContext: parentCtx,
        );

        await tester.runAsync(
          () => service.runDelegatedSubagent(
            settings: settings,
            assistant: null,
            args: {'agent': 'full_del', 'task': 'check this'},
            launch: launch,
            conversationId: 'conv_del_full',
            workspacePath: null,
            messageId: 'm_del',
            toolCallId: 'd_del',
            excludeLastUserMessage: true,
          ),
        );

        final req = transport.requests.single;
        expect(req.sessionId, 'conv_del_full');
        expect(req.messages[0]['content'], 'PARENT_SYS_FOR_DELEGATE');
        expect(
          req.messages.any(
            (m) => (m['content'] ?? '') == '@full_del check this',
          ),
          isFalse,
        );
        expect(req.messages.any((m) => m['name'] == 'write_todos'), isFalse);
        expect(req.messages.last['role'], 'user');
        expect(req.messages.last['content'], contains('Task:\ncheck this'));
      },
    );

    test('SubagentRunner over-budget guard middle-prunes cached parent tool output to avoid dropping turns', () async {
      final captured = <SubagentRoundRequest>[];
      final runner = SubagentRunner(
        gate: SerialGate(),
        sendRound: (req) async {
          captured.add(req);
          return Stream<ChatStreamChunk>.fromIterable([
            ChatStreamChunk(content: 'DONE', isDone: false, totalTokens: 50),
          ]);
        },
        onToolCall: (_) async => 'ok',
      );

      final hugeResult = 'HEAD_${'X' * 12000}_TAIL';
      final forkMessages = <Map<String, dynamic>>[
        {'role': 'system', 'content': 'SYS'},
        {'role': 'user', 'content': 'EARLIER_IMPORTANT_TURN'},
        {
          'role': 'assistant',
          'content': '',
          'tool_calls': [
            {
              'id': 'c1',
              'type': 'function',
              'function': {
                'name': 'file_read',
                'arguments': '{"path":"a.txt"}',
              },
            },
          ],
        },
        {
          'role': 'tool',
          'tool_call_id': 'c1',
          'name': 'file_read',
          'content': hugeResult,
        },
        {'role': 'user', 'content': 'Task:\nSummarize findings'},
      ];

      final outcome = await runner.run(
        const SubagentSpec(
          task: 'Summarize findings',
          // guardBudget = 13500 - (8192 + 2048) = 3260 tokens (< ~4050 unpruned, > ~1850 pruned)
          contextWindowTokens: 13500,
          maxOutputTokens: 8192,
        ),
        forkMessages: forkMessages,
        cachePrefixLength: 4,
      );

      expect(outcome.status, 'finished');
      expect(outcome.contextTrimmed, isFalse);
      final sent = captured.single.messages;
      expect(sent[1]['content'], 'EARLIER_IMPORTANT_TURN');
      expect(
        sent[3]['content'],
        contains('[... tool result middle pruned ...]'),
      );
    });
  });

  group('ad-hoc custom subagents & monotonic read_only', () {
    List<Map<String, dynamic>> sampleTools() => [
      for (final name in ['file_read', 'file_write', 'shell_run'])
        {
          'type': 'function',
          'function': {
            'name': name,
            'description': 'tool $name',
            'parameters': {'type': 'object', 'properties': {}},
          },
        },
    ];

    testWidgets(
      'general + read_only:true omits [Profile: General], strips write tools, blocks writes, and stays read-only on resume',
      (tester) async {
        final transport = _Transport()
          ..firstRoundToolCalls = [
            ToolCallInfo(
              id: 'tc_w1',
              name: 'file_write',
              arguments: const {'path': 'a.txt', 'content': 'hack'},
            ),
          ];
        final service = await _buildService(tester, transport);
        final launch = SubagentLaunchConfig(
          providerKey: 'p',
          modelId: 'm',
          tools: sampleTools(),
        );
        final handler = service.buildToolCallHandler(
          _Settings(),
          null,
          conversationId: 'conv_adhoc_ro',
          subagentContext: launch,
        )!;

        final raw = await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'agent': 'general',
            'role': 'Security Auditor: inspect auth boundaries strictly.',
            'read_only': true,
            'task': 'Audit auth module',
          }, toolCallId: 'call_adhoc_1'),
        );
        final decoded = jsonDecode(raw!) as Map<String, dynamic>;
        expect(decoded['status'], 'finished');
        final sessionId = decoded['session_id'] as String;
        expect(
          SubagentSessionStore.shared.get(sessionId, 'conv_adhoc_ro')?.readOnly,
          isTrue,
        );

        // System prompt highlights custom role without `[Profile: General]` noise.
        final req1 = transport.requests[0];
        final sysPrompt = req1.messages[0]['content'] as String;
        expect(
          sysPrompt,
          contains(
            'Your role: Security Auditor: inspect auth boundaries strictly.',
          ),
        );
        expect(sysPrompt, isNot(contains('[Profile: General]')));
        expect(sysPrompt, contains('Read-only mode:'));
        expect(
          req1.tools?.map((t) => (t['function'] as Map)['name']).toList(),
          ['file_read'],
        );

        // Runtime enforcement blocked file_write as read_only_subagent.
        final req2 = transport.requests[1];
        final toolResult = jsonDecode(
          req2.messages.last['content'] as String,
        ) as Map<String, dynamic>;
        expect(toolResult['error'], 'read_only_subagent');

        // Resuming the session without `read_only: true` must stay read-only!
        await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'agent': 'general',
            'session_id': sessionId,
            'read_only': false,
            'task': 'Verify one more file',
          }, toolCallId: 'call_adhoc_2'),
        );
        final resumedReq = transport.requests.last;
        expect(
          resumedReq.tools?.map((t) => (t['function'] as Map)['name']).toList(),
          ['file_read'],
        );
      },
    );

    testWidgets(
      'read_only:false cannot relax a built-in read-only profile like reviewer',
      (tester) async {
        final transport = _Transport()
          ..firstRoundToolCalls = [
            ToolCallInfo(
              id: 'tc_w_ro',
              name: 'file_write',
              arguments: const {'path': 'a.txt', 'content': 'hack'},
            ),
          ];
        final service = await _buildService(tester, transport);
        final launch = SubagentLaunchConfig(
          providerKey: 'p',
          modelId: 'm',
          tools: sampleTools(),
        );
        final handler = service.buildToolCallHandler(
          _Settings(),
          null,
          conversationId: 'conv_ro_clamp',
          subagentContext: launch,
        )!;

        await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'agent': 'reviewer',
            'read_only': false, // Must NEVER relax reviewer's readOnly guard.
            'task': 'Try to edit code',
          }, toolCallId: 'call_ro_clamp'),
        );

        final req1 = transport.requests[0];
        expect(
          req1.tools?.map((t) => (t['function'] as Map)['name']).toList(),
          ['file_read'],
        );
        final req2 = transport.requests[1];
        final toolResult = jsonDecode(
          req2.messages.last['content'] as String,
        ) as Map<String, dynamic>;
        expect(toolResult['error'], 'read_only_subagent');
      },
    );

    testWidgets(
      'ad-hoc custom subagent (agent omitted) is decoupled from general Settings overrides',
      (tester) async {
        final transport = _Transport();
        final service = await _buildService(tester, transport);
        final parentCtx =
            SubagentParentContext(
              initialMessages: [
                {'role': 'system', 'content': 'PARENT_SYS'},
                {'role': 'user', 'content': 'Let us harden auth.'},
                {'role': 'assistant', 'content': 'PARENT_PROSE_CONTEXT'},
              ],
            )..onToolExecuted(
              const AgentToolCall(
                toolCallId: 'p_read_1',
                name: 'file_read',
                arguments: {'path': 'auth.dart'},
              ),
              'PARENT_TOOL_EVIDENCE',
            );

        // Lock down `general` in Settings heavily: different model, readOnly,
        // custom instructions, none contextMode, maxSteps=1, tokenBudget=1000.
        final settings = _Settings([
          for (final p in SubagentProfiles.builtIns)
            if (p.id == 'general')
              p.copyWith(
                instructions: 'GENERAL_CUSTOM_INSTRUCTIONS',
                readOnly: true,
                contextMode: SubagentContextMode.none,
                providerKey: 'other_p',
                modelId: 'm_general',
                maxSteps: 1,
                tokenBudget: 1000,
              )
            else
              p,
        ]);

        final parentTools = <Map<String, dynamic>>[
          {
            'type': 'function',
            'function': {
              'name': spawnSubagentToolName,
              'description': 'spawn',
              'parameters': {'type': 'object', 'properties': {}},
            },
          },
          ...sampleTools(),
        ];
        final launch = SubagentLaunchConfig(
          providerKey: 'p',
          modelId: 'm',
          tools: parentTools,
          parentContext: parentCtx,
        );
        final handler = service.buildToolCallHandler(
          settings,
          null,
          conversationId: 'conv_adhoc_free',
          subagentContext: launch,
        )!;

        final raw = await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'role': 'Security Implementer',
            'context_mode': 'conversation',
            'read_only': false,
            'allowed_tools': ['file_read', 'file_write', spawnSubagentToolName],
            'max_steps': 10,
            'task': 'Inspect and patch auth.dart',
          }, toolCallId: 'call_free_1'),
        );
        final resultJson = jsonDecode(raw!) as Map<String, dynamic>;
        expect(resultJson['status'], 'finished');
        expect(resultJson.containsKey('profile'), isFalse);

        final req = transport.requests.single;
        // Follows parent model, NOT general's override.
        expect(req.providerKey, 'p');
        expect(req.modelId, 'm');
        // Uses parent's requested allowed_tools (excluding spawn_subagent) and
        // is NOT forced read-only by `general`.
        expect(req.tools?.map((t) => (t['function'] as Map)['name']).toList(), [
          'file_read',
          'file_write',
        ]);
        final sysPrompt = req.messages[0]['content'] as String;
        expect(sysPrompt, contains('Your role: Security Implementer'));
        expect(sysPrompt, isNot(contains('GENERAL_CUSTOM_INSTRUCTIONS')));
        expect(sysPrompt, isNot(contains('[Profile:')));
        expect(sysPrompt, contains('at most 10 tool rounds'));
        // Inherited conversation prose + tool evidence without general's `none` clamp!
        final userMsg = req.messages[1]['content'] as String;
        expect(userMsg, contains('PARENT_PROSE_CONTEXT'));
        expect(userMsg, contains('PARENT_TOOL_EVIDENCE'));
      },
    );

    testWidgets(
      'ad-hoc full fork + read_only + allowed_tools preserves guards on resume and enforces session mismatch',
      (tester) async {
        final transport = _Transport()
          ..firstRoundToolCalls = [
            ToolCallInfo(
              id: 'tc_w',
              name: 'file_write',
              arguments: const {'path': 'a.txt', 'content': 'x'},
            ),
            ToolCallInfo(
              id: 'tc_r',
              name: 'web_fetch',
              arguments: const {'url': 'https://example.com'},
            ),
          ];
        final service = await _buildService(tester, transport);
        final parentCtx = SubagentParentContext(
          initialMessages: [
            {'role': 'system', 'content': 'PARENT_SYS_PREFIX'},
            {'role': 'user', 'content': 'Previous Q'},
            {'role': 'assistant', 'content': 'Previous A'},
          ],
        );
        final launch = SubagentLaunchConfig(
          providerKey: 'p',
          modelId: 'm',
          tools: sampleTools(),
          parentContext: parentCtx,
        );
        final handler = service.buildToolCallHandler(
          _Settings(),
          null,
          conversationId: 'conv_adhoc_fork',
          subagentContext: launch,
        )!;

        final firstRaw = await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'role': 'Forked Auditor',
            'context_mode': 'full',
            'read_only': true,
            'allowed_tools': ['file_read', 'file_write'],
            'task': 'Audit full prefix safely',
          }, toolCallId: 'call_fork_1'),
        );
        final firstJson = jsonDecode(firstRaw!) as Map<String, dynamic>;
        expect(firstJson['status'], 'finished');
        expect(firstJson.containsKey('profile'), isFalse);
        final sessionId = firstJson['session_id'] as String;

        final stored = SubagentSessionStore.shared.get(
          sessionId,
          'conv_adhoc_fork',
        )!;
        expect(stored.profileId, '');
        expect(stored.isFullFork, isTrue);
        expect(stored.readOnly, isTrue);
        expect(stored.allowedTools, {'file_read'});

        // First round used Cache-Safe Fork (conversation sessionId + full tools).
        final req1 = transport.requests[0];
        expect(req1.sessionId, 'conv_adhoc_fork');
        expect(req1.messages[0]['content'], 'PARENT_SYS_PREFIX');
        expect(
          req1.messages.last['content'],
          contains('Your role: Forked Auditor'),
        );
        expect(req1.messages.last['content'], isNot(contains('[Profile:')));

        // Both child calls in round 1 were blocked cleanly (`read_only_subagent`
        // for file_write, `tool_not_allowed` for disallowed web_fetch).
        final req2 = transport.requests[1];
        final toolResults = req2.messages
            .where((m) => m['role'] == 'tool')
            .map(
              (m) => jsonDecode(m['content'] as String) as Map<String, dynamic>,
            )
            .toList();
        expect(toolResults[0]['error'], 'read_only_subagent');
        expect(toolResults[1]['error'], 'tool_not_allowed');
        expect(toolResults[1]['message'], contains('This custom subagent'));

        // Mismatch check: passing `agent: 'general'` for an ad-hoc session fails.
        final mismatchRaw = await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'agent': 'general',
            'session_id': sessionId,
            'task': 'Try hijacking ad-hoc session',
          }, toolCallId: 'call_mismatch_1'),
        );
        final mismatchJson = jsonDecode(mismatchRaw!) as Map<String, dynamic>;
        expect(mismatchJson['error'], 'session_profile_mismatch');
        expect(mismatchJson['message'], contains('omit "agent"'));

        // Resume omitting `agent` preserves full fork, readOnly, and allowedTools
        // even if the resume attempts to relax them.
        transport.firstRoundToolCalls = null;
        await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'session_id': sessionId,
            'read_only': false,
            'allowed_tools': ['file_read', 'shell_run'],
            'context_mode': 'none',
            'task': 'Continue audit',
          }, toolCallId: 'call_fork_2'),
        );
        final resumedReq = transport.requests.last;
        expect(resumedReq.sessionId, 'conv_adhoc_fork');
        expect(
          SubagentSessionStore.shared
              .get(sessionId, 'conv_adhoc_fork')
              ?.allowedTools,
          {'file_read'},
        );
      },
    );

    testWidgets(
      'omitting agent rejects resuming a named preset session with clear hint',
      (tester) async {
        SubagentSessionStore.shared.put(
          SubagentSession(
            id: 'rev_s1',
            conversationId: 'conv_preset_mismatch',
            profileId: 'reviewer',
            messages: const [
              {'role': 'system', 'content': 'sys'},
              {'role': 'user', 'content': 'Task:\nreview'},
            ],
          ),
        );
        final service = await _buildService(tester, _Transport());
        final handler = service.buildToolCallHandler(
          _Settings(),
          null,
          conversationId: 'conv_preset_mismatch',
          subagentContext: SubagentLaunchConfig(
            providerKey: 'p',
            modelId: 'm',
            tools: sampleTools(),
          ),
        )!;

        final raw = await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'session_id': 'rev_s1',
            'task': 'resume without agent',
          }, toolCallId: 'call_pm_1'),
        );
        final json = jsonDecode(raw!) as Map<String, dynamic>;
        expect(json['error'], 'session_profile_mismatch');
        expect(json['message'], contains('"agent": "reviewer"'));
      },
    );

    testWidgets(
      'ad-hoc allowed_tools: [] runs as pure reasoning helper and rejects tools on resume',
      (tester) async {
        final transport = _Transport();
        final service = await _buildService(tester, transport);
        final handler = service.buildToolCallHandler(
          _Settings(),
          null,
          conversationId: 'conv_no_tools',
          subagentContext: SubagentLaunchConfig(
            providerKey: 'p',
            modelId: 'm',
            tools: sampleTools(),
          ),
        )!;

        final raw = await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'role': 'Copy Editor',
            'allowed_tools': <dynamic>[],
            'task': 'Polish the changelog tone',
          }, toolCallId: 'call_nt_1'),
        );
        final json = jsonDecode(raw!) as Map<String, dynamic>;
        expect(json['status'], 'finished');
        final sessionId = json['session_id'] as String;

        final req1 = transport.requests.single;
        expect(req1.tools, isNull);
        expect(
          req1.messages[0]['content'],
          contains('No tools are available for this task'),
        );

        // Resuming without specifying allowed_tools still retains empty tool list
        // and rejects any hallucinated tool call.
        transport.nextRoundToolCalls = [
          ToolCallInfo(
            id: 'tc_hallucinated',
            name: 'file_read',
            arguments: const {'path': 'a.txt'},
          ),
        ];
        await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'session_id': sessionId,
            'allowed_tools': ['file_read'],
            'task': 'Try reading a file',
          }, toolCallId: 'call_nt_2'),
        );
        final resumedReq = transport.requests[1];
        expect(resumedReq.tools, isNull);
        final err = jsonDecode(
          transport.requests[2].messages.last['content'] as String,
        ) as Map<String, dynamic>;
        expect(err['error'], 'tool_not_allowed');
        expect(err['message'], contains('This custom subagent'));
      },
    );

    testWidgets(
      'preset profile + allowed_tools narrows monotonically without escalation',
      (tester) async {
        final transport = _Transport();
        final service = await _buildService(tester, transport);
        final handler = service.buildToolCallHandler(
          _Settings(),
          null,
          conversationId: 'conv_preset_narrow',
          subagentContext: SubagentLaunchConfig(
            providerKey: 'p',
            modelId: 'm',
            tools: sampleTools(),
          ),
        )!;

        await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'agent': 'reviewer',
            'allowed_tools': ['file_read', 'file_write', 'shell_run'],
            'task': 'Read only file_read',
          }, toolCallId: 'call_pn_1'),
        );
        final req = transport.requests.single;
        expect(req.tools?.map((t) => (t['function'] as Map)['name']).toList(), [
          'file_read',
        ]);
      },
    );

    testWidgets(
      'allowed_tools canonicalizes fetch aliases, rejects empty/unknown lists fail-closed, and strips typos in fork prompts',
      (tester) async {
        final transport = _Transport();
        final service = await _buildService(tester, transport);
        final toolsWithWebFetch = <Map<String, dynamic>>[
          ...sampleTools(),
          {
            'type': 'function',
            'function': {
              'name': 'web_fetch',
              'description': 'fetch',
              'parameters': {'type': 'object', 'properties': {}},
            },
          },
        ];
        final parentCtx = SubagentParentContext(
          initialMessages: [
            {'role': 'system', 'content': 'SYS'},
            {'role': 'user', 'content': 'Hi'},
            {'role': 'assistant', 'content': 'Hello'},
          ],
        );
        final handler = service.buildToolCallHandler(
          _Settings(),
          null,
          conversationId: 'conv_alias_typo',
          subagentContext: SubagentLaunchConfig(
            providerKey: 'p',
            modelId: 'm',
            tools: toolsWithWebFetch,
            parentContext: parentCtx,
          ),
        )!;

        // 1. Legacy fetch_markdown alias canonicalizes to web_fetch cleanly.
        await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'allowed_tools': ['fetch_markdown'],
            'task': 'Fetch docs',
          }, toolCallId: 'call_at_1'),
        );
        final reqAlias = transport.requests.single;
        expect(
          reqAlias.tools?.map((t) => (t['function'] as Map)['name']).toList(),
          ['web_fetch'],
        );
        expect(reqAlias.webFetchEnabled, isTrue);

        // 2. All-unknown/typo non-empty list fails fast before any transport call.
        final badRaw = await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'allowed_tools': ['read_file', 'grep'],
            'task': 'Read files',
          }, toolCallId: 'call_at_2'),
        );
        final badJson = jsonDecode(badRaw!) as Map<String, dynamic>;
        expect(badJson['error'], 'invalid_allowed_tools');
        expect(badJson['message'], contains('file_read'));
        expect(badJson['message'], contains('web_fetch'));
        expect(transport.requests, hasLength(1));

        // 3. Partial typo in `full` fork mode is stripped from Permitted tools.
        await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'context_mode': 'full',
            'allowed_tools': ['file_read', 'read_file_typo'],
            'task': 'Inspect code',
          }, toolCallId: 'call_at_3'),
        );
        final reqFork = transport.requests.last;
        final forkUserMsg = reqFork.messages.last['content'] as String;
        expect(forkUserMsg, contains('Permitted tools: file_read.'));
        expect(forkUserMsg, isNot(contains('read_file_typo')));
      },
    );

    testWidgets(
      'non-fork subagents gate server-side webFetchEnabled by permitted tools while full fork keeps parity',
      (tester) async {
        final transport = _Transport();
        final service = await _buildService(tester, transport);
        final toolsWithWebFetch = <Map<String, dynamic>>[
          ...sampleTools(),
          {
            'type': 'function',
            'function': {
              'name': 'web_fetch',
              'description': 'fetch',
              'parameters': {'type': 'object', 'properties': {}},
            },
          },
        ];
        final parentCtx = SubagentParentContext(
          initialMessages: [
            {'role': 'system', 'content': 'SYS'},
            {'role': 'user', 'content': 'Hi'},
            {'role': 'assistant', 'content': 'Hello'},
          ],
        );
        final handler = service.buildToolCallHandler(
          _Settings(),
          null,
          conversationId: 'conv_wf_gate',
          subagentContext: SubagentLaunchConfig(
            providerKey: 'p',
            modelId: 'm',
            tools: toolsWithWebFetch,
            parentContext: parentCtx,
          ),
        )!;

        // Non-fork zero tools -> webFetchEnabled false
        await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'allowed_tools': <dynamic>[],
            'task': 'Reason only',
          }, toolCallId: 'call_wf_1'),
        );
        expect(transport.requests.last.webFetchEnabled, isFalse);

        // Non-fork file_read only -> webFetchEnabled false
        await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'allowed_tools': ['file_read'],
            'task': 'Read local file',
          }, toolCallId: 'call_wf_2'),
        );
        expect(transport.requests.last.webFetchEnabled, isFalse);

        // Preset explore -> webFetchEnabled false
        await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'agent': 'explore',
            'task': 'Explore local files',
          }, toolCallId: 'call_wf_3'),
        );
        expect(transport.requests.last.webFetchEnabled, isFalse);

        // Unrestricted ad-hoc -> webFetchEnabled true
        await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'task': 'General work',
          }, toolCallId: 'call_wf_4'),
        );
        expect(transport.requests.last.webFetchEnabled, isTrue);

        // Non-fork with web_fetch -> webFetchEnabled true
        await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'allowed_tools': ['web_fetch'],
            'task': 'Fetch page',
          }, toolCallId: 'call_wf_5'),
        );
        expect(transport.requests.last.webFetchEnabled, isTrue);

        // Full fork with file_read only keeps webFetchEnabled true for KV cache parity
        await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'context_mode': 'full',
            'allowed_tools': ['file_read'],
            'task': 'Forked local read',
          }, toolCallId: 'call_wf_6'),
        );
        expect(transport.requests.last.webFetchEnabled, isTrue);
      },
    );

    testWidgets(
      'resuming a session with tightened read_only or allowed_tools appends updated constraints notice',
      (tester) async {
        final transport = _Transport();
        final service = await _buildService(tester, transport);
        final parentCtx = SubagentParentContext(
          initialMessages: [
            {'role': 'system', 'content': 'PARENT_SYS'},
            {'role': 'user', 'content': 'Initial Q'},
            {'role': 'assistant', 'content': 'Initial A'},
          ],
        );
        final handler = service.buildToolCallHandler(
          _Settings(),
          null,
          conversationId: 'conv_tighten_resume',
          subagentContext: SubagentLaunchConfig(
            providerKey: 'p',
            modelId: 'm',
            tools: sampleTools(),
            parentContext: parentCtx,
          ),
        )!;

        final firstRaw = await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'context_mode': 'full',
            'read_only': false,
            'task': 'Explore and maybe edit',
          }, toolCallId: 'call_tr_1'),
        );
        final sessionId =
            (jsonDecode(firstRaw!) as Map<String, dynamic>)['session_id']
                as String;
        final prefixCount = transport.requests.single.messages.length;

        // Tighten both read_only and allowed_tools on resume.
        await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'session_id': sessionId,
            'read_only': true,
            'allowed_tools': ['file_read'],
            'task': 'Now strictly read-only summary',
          }, toolCallId: 'call_tr_2'),
        );
        final tightenedMsgs = transport.requests[1].messages;
        expect(tightenedMsgs[0]['content'], 'PARENT_SYS');
        expect(tightenedMsgs.length, greaterThan(prefixCount));
        final followUpMsg = tightenedMsgs.last['content'] as String;
        expect(
          followUpMsg,
          contains('[Updated constraints for this follow-up]'),
        );
        expect(followUpMsg, contains('Read-only mode is now active'));
        expect(
          followUpMsg,
          contains('Permitted tools are now restricted to: file_read.'),
        );
        expect(
          followUpMsg,
          contains('Task (follow-up):\nNow strictly read-only summary'),
        );

        // Next resume with same restrictions must NOT repeat the notice.
        await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'session_id': sessionId,
            'read_only': true,
            'allowed_tools': ['file_read'],
            'task': 'One more read check',
          }, toolCallId: 'call_tr_3'),
        );
        final thirdFollowUp =
            transport.requests[2].messages.last['content'] as String;
        expect(thirdFollowUp, 'Task (follow-up):\nOne more read check');
      },
    );

    testWidgets(
      'zero-tool ad-hoc prompt omits contradictory tool instructions',
      (tester) async {
        final transport = _Transport();
        final service = await _buildService(tester, transport);
        final handler = service.buildToolCallHandler(
          _Settings(),
          null,
          conversationId: 'conv_zero_prompt',
          subagentContext: SubagentLaunchConfig(
            providerKey: 'p',
            modelId: 'm',
            tools: sampleTools(),
          ),
        )!;

        await tester.runAsync(
          () => handler(spawnSubagentToolName, {
            'role': 'Editorial Reviewer',
            'allowed_tools': <dynamic>[],
            'task': 'Draft concise summary',
          }, toolCallId: 'call_zp_1'),
        );
        final sysPrompt =
            transport.requests.single.messages[0]['content'] as String;
        expect(sysPrompt, contains('No tools are available for this task'));
        expect(sysPrompt, isNot(contains('tool rounds')));
        expect(sysPrompt, isNot(contains('approval_required')));
        expect(sysPrompt, isNot(contains('verify with tools')));
      },
    );

    testWidgets(
      'parallel subagent extras persist without overwriting each other',
      (tester) async {
        final transport = _Transport();
        final chat = _RecordingChatService();
        final service = await _buildService(
          tester,
          transport,
          chatService: chat,
        );
        final handler = service.buildToolCallHandler(
          _Settings(),
          null,
          conversationId: 'conv_extras',
          messageId: 'm1',
          subagentContext: const SubagentLaunchConfig(
            providerKey: 'p',
            modelId: 'm',
            tools: <Map<String, dynamic>>[],
          ),
        )!;

        final results = await tester.runAsync(
          () => Future.wait<String>([
            handler(spawnSubagentToolName, {'task': 'one'}, toolCallId: 't1'),
            handler(spawnSubagentToolName, {'task': 'two'}, toolCallId: 't2'),
          ]),
        );

        expect(results, everyElement(isNotNull));
        expect(chat.events.keys, containsAll(<String>['t1', 't2']));
      },
    );
  });
}
