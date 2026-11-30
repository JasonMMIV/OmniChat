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

class _Settings extends ChangeNotifier implements SettingsProvider {
  @override
  bool isWorkspaceToolEnabled(String toolName) => true;

  @override
  List<SubagentProfile> get subagentProfiles => SubagentProfiles.builtIns;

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
    if (toolCall && (failAfterCalls != null || hangAfterCalls != null ? callNo == 1 : true)) {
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
    chatService: _ChatService(),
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

  testWidgets('multi-round transport error preserves session_id and resumes cleanly', (
    tester,
  ) async {
    final transport = _Transport()
      ..toolCall = true
      ..failAfterCalls = 1;
    final service = await _buildService(tester, transport);
    final parentCtx = SubagentParentContext(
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
    expect(SubagentSessionStore.shared.get(sessionId, 'c_err_multi'), isNotNull);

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
    expect(resumeMsgs.last['content'], 'Task (follow-up):\nsummarize what you found');
    expect(
      resumeMsgs.where((m) => (m['content']?.toString() ?? '').contains('PARENT_TOOL_EVIDENCE')),
      hasLength(1),
    );
  });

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

  testWidgets('parent context inheritance enforces profile ceiling for spawn and @profile', (
    tester,
  ) async {
    final transport = _Transport();
    final service = await _buildService(tester, transport);
    final parentCtx = SubagentParentContext(
      initialMessages: [
        {'role': 'user', 'content': 'Earlier user turn'},
        {'role': 'assistant', 'content': 'PARENT_PROSE_SECRET'},
        {
          'role': 'user',
          'content': '@reviewer check latest change',
        },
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
    expect(delegatedReviewerMsg, isNot(contains('@reviewer check latest change')));
  });

  group('trimTrailingIncompleteToolCall & SubagentRunner cancel race', () {
    test('trimTrailingIncompleteToolCall handles unpaired, partial, dangling, and valid pairs', () {
      // 1. Trailing unpaired assistant(tool_calls) is removed.
      final unpaired = <Map<String, dynamic>>[
        {'role': 'user', 'content': 'Task:\ngo'},
        {
          'role': 'assistant',
          'content': '',
          'tool_calls': [
            {'id': 'c1', 'type': 'function', 'function': {'name': 'file_read', 'arguments': '{}'}},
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
            {'id': 'c1', 'type': 'function', 'function': {'name': 'file_read', 'arguments': '{}'}},
            {'id': 'c2', 'type': 'function', 'function': {'name': 'file_info', 'arguments': '{}'}},
          ],
        },
        {'role': 'tool', 'tool_call_id': 'c1', 'name': 'file_read', 'content': 'ok'},
      ];
      trimTrailingIncompleteToolCall(partial);
      expect(partial, hasLength(1));
      expect(partial.single['role'], 'user');

      // 3. Dangling role:'tool' without preceding assistant(tool_calls) is stripped.
      final dangling = <Map<String, dynamic>>[
        {'role': 'user', 'content': 'Task:\ngo'},
        {'role': 'tool', 'tool_call_id': 'orphan', 'name': 'file_read', 'content': 'x'},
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
            {'id': 'c1', 'type': 'function', 'function': {'name': 'file_read', 'arguments': '{}'}},
          ],
        },
        {'role': 'tool', 'tool_call_id': 'c1', 'name': 'file_read', 'content': 'ok'},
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
}
