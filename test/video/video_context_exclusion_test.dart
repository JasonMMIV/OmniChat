// Text-model context exclusion: every consumer of the shared projection must
// drop the whole video turn (assistant part + paired user prompt). Timeline /
// unfiltered projection defaults stay untouched.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/models/assistant.dart';
import 'package:OmniChat/core/models/chat_message.dart';
import 'package:OmniChat/core/models/context_checkpoint.dart';
import 'package:OmniChat/core/models/conversation.dart';
import 'package:OmniChat/core/providers/assistant_provider.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/api/chat_api_service.dart';
import 'package:OmniChat/core/services/chat/chat_service.dart';
import 'package:OmniChat/core/services/chat/chat_turn_service.dart';
import 'package:OmniChat/core/services/chat/compression/context_projection.dart';
import 'package:OmniChat/core/services/chat/compression/turn_range_planner.dart';
import 'package:OmniChat/core/services/chat/conversation_mentions.dart';
import 'package:OmniChat/core/services/chat/recent_chats_prompts.dart';
import 'package:OmniChat/core/services/chat/recent_chats_snapshot_store.dart';
import 'package:OmniChat/core/services/chat/recent_chats_tool_handler.dart';
import 'package:OmniChat/core/services/chat/recent_chats_tools.dart';
import 'package:OmniChat/core/services/chat/storage/message_part_codec.dart';
import 'package:OmniChat/core/services/chat/storage/sqlite_chat_storage.dart';
import 'package:OmniChat/core/services/video/video_model_capabilities.dart';
import 'package:OmniChat/features/home/services/context_usage_service.dart';
import 'package:OmniChat/features/home/services/message_builder_service.dart';
import 'package:OmniChat/features/home/services/recent_chats_service.dart';

const String _model = 'doubao-seedance-2-5-260628';

class _FakeDigestSettings extends ChangeNotifier implements SettingsProvider {
  @override
  String get summaryPrompt => '';

  @override
  String? get summaryModelProvider => 'p1';

  @override
  String? get summaryModelId => 'model-a';

  @override
  String? get currentModelProvider => 'p1';

  @override
  String? get currentModelId => 'model-a';

  @override
  ProviderConfig getProviderConfig(String key, {String? defaultName}) {
    return ProviderConfig(
      id: key,
      enabled: true,
      name: 'Provider',
      apiKey: 'k',
      baseUrl: 'https://relay.example/v1',
      providerType: ProviderKind.openai,
      models: const <String>['model-a'],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<
  ({
    Conversation conversation,
    ChatMessage u0,
    ChatMessage a0,
    ChatMessage uv,
    ChatMessage av,
    ChatMessage u1,
    ChatMessage a1,
  })
>
_seedServiceConversation(ChatService service, {String title = 'Chat'}) async {
  final conversation = await service.createConversation(
    title: title,
    assistantId: 'a1',
  );
  final u0 = await service.addMessage(
    conversationId: conversation.id,
    role: 'user',
    content: 'hello earlier',
    groupId: 'g0',
  );
  final a0 = await service.addMessage(
    conversationId: conversation.id,
    role: 'assistant',
    content: 'reply earlier',
    groupId: 'g1',
  );
  final uv = await service.addMessage(
    conversationId: conversation.id,
    role: 'user',
    content: 'video secret prompt @conv:Other chat',
    groupId: 'g2',
  );
  final av = await service.addMessage(
    conversationId: conversation.id,
    role: 'assistant',
    content: '',
    groupId: 'g3',
    modelId: _model,
    providerId: 'ark',
  );
  await service.upsertVideoGenerationPart(
    assistantMessageId: av.id,
    argumentsJson: encodeVideoGenerationArguments(
      prompt: 'video secret prompt @conv:Other chat',
      providerKey: 'ark',
      modelId: _model,
      options: const VideoGenerationOptions(
        aspectRatio: '16:9',
        durationSec: 5,
        resolution: '720p',
        mode: 'text',
      ),
    ),
    metadataJson: jsonEncode(
      VideoGenerationJobMetadata(
        jobId: 'job-${av.id}',
        jobState: VideoJobState.succeeded,
        providerKey: 'ark',
        modelId: _model,
        userMessageId: uv.id,
        createdAtMs: 1,
        updatedAtMs: 2,
      ).toJson(),
    ),
    status: kPartStatusCompleted,
    content: jsonEncode(<String, dynamic>{'path': '/videos/vid_done.mp4'}),
  );
  final u1 = await service.addMessage(
    conversationId: conversation.id,
    role: 'user',
    content: 'latest question',
    groupId: 'g4',
  );
  final a1 = await service.addMessage(
    conversationId: conversation.id,
    role: 'assistant',
    content: 'latest answer',
    groupId: 'g5',
  );
  await service.ensureConversationLoaded(conversation.id);
  return (
    conversation: service.getConversation(conversation.id)!,
    u0: u0,
    a0: a0,
    uv: uv,
    av: av,
    u1: u1,
    a1: a1,
  );
}

Map<String, dynamic> _payload(String? raw) {
  expect(raw, isNotNull);
  expect(raw!.startsWith(RecentChatsPrompts.resultOpenTag), isTrue);
  expect(raw.endsWith(RecentChatsPrompts.resultCloseTag), isTrue);
  final json = raw.substring(
    RecentChatsPrompts.resultOpenTag.length,
    raw.length - RecentChatsPrompts.resultCloseTag.length,
  );
  return (jsonDecode(json) as Map).cast<String, dynamic>();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory directory;
  late SqliteChatStorage storage;
  late ChatService service;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('omnichat_video_ctx_');
    Hive.init(directory.path);
    storage = SqliteChatStorage(
      directory: directory,
      appVersion: 'test',
      background: false,
    );
    await storage.initialize();
    service = ChatService(storage: storage);
    await service.init();
  });

  tearDown(() async {
    ChatApiService.debugClientFactory = null;
    await service.close();
    await Hive.close();
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  });

  Future<BuildContext> pumpContext(WidgetTester tester) async {
    late BuildContext captured;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            captured = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    return captured;
  }

  testWidgets(
    'MessageBuilderService excludes the video turn and keeps compression boundaries intact',
    (tester) async {
      final ctx = await pumpContext(tester);
      final seed = await _seedServiceConversation(service);
      final messages = service.getMessages(seed.conversation.id);
      await service.ensureToolEventsLoaded(messages.map((m) => m.id));
      final excluded = service
          .getVideoTurnMessageIds(seed.conversation.id)
          .allIds;
      expect(excluded, <String>{seed.uv.id, seed.av.id});

      final builder = MessageBuilderService(
        chatService: service,
        contextProvider: ctx,
      );
      String joined(List<Map<String, dynamic>> out) =>
          out.map((m) => '${m['content'] ?? ''}').join('\n');

      final filtered = builder.buildApiMessages(
        messages: messages,
        versionSelections: const <String, int>{},
        currentConversation: seed.conversation,
        includeToolMessages: true,
        excludedMessageIds: excluded,
      );
      final filteredText = joined(filtered);
      expect(filteredText, contains('hello earlier'));
      expect(filteredText, contains('reply earlier'));
      expect(filteredText, contains('latest question'));
      expect(filteredText, contains('latest answer'));
      expect(filteredText, isNot(contains('video secret prompt')));
      expect(
        filtered.where(
          (m) => m['role'] == 'assistant' && (m['content'] ?? '') == '',
        ),
        isEmpty,
      );

      // Control: without the exclusion the video prompt would leak.
      final unfiltered = builder.buildApiMessages(
        messages: messages,
        versionSelections: const <String, int>{},
        currentConversation: seed.conversation,
        includeToolMessages: true,
      );
      expect(joined(unfiltered), contains('video secret prompt'));

      // Auto-compaction boundary landing inside the video turn must not leak
      // or split the pair into the summary / tail.
      final compactConv = Conversation(
        id: seed.conversation.id,
        title: 't',
        messageIds: messages.map((m) => m.id).toList(),
        compactBeforeIndex: 3, // right between uv (2) and av (3)
      );
      final compacted = builder.buildApiMessages(
        messages: messages,
        versionSelections: const <String, int>{},
        currentConversation: compactConv,
        includeToolMessages: true,
        enableAutoCompaction: true,
        excludedMessageIds: excluded,
      );
      final compactText = joined(compacted);
      expect(compactText, isNot(contains('video secret prompt')));
      expect(compactText, contains('latest question'));
      expect(compactText, contains('latest answer'));

      // Manual checkpoint projection also keeps the video turn out.
      final checkpoint = ContextCheckpoint(
        id: 'cp1',
        conversationId: seed.conversation.id,
        summary: 'CHECKPOINT SUMMARY',
        originalSummary: 'CHECKPOINT SUMMARY',
        sourceStartGroupId: 'g0',
        sourceEndGroupId: 'g1',
        keepFromGroupId: 'g4',
        sourceFingerprint: 'f',
        templateId: 'general',
        status: ContextCheckpointStatus.active,
        createdAt: DateTime(2026, 12, 1),
        updatedAt: DateTime(2026, 12, 1),
      );
      final checkpointed = builder.buildApiMessages(
        messages: messages,
        versionSelections: const <String, int>{},
        currentConversation: seed.conversation,
        includeToolMessages: true,
        contextCheckpoints: <ContextCheckpoint>[checkpoint],
        excludedMessageIds: excluded,
      );
      expect(
        checkpointed.first['content'],
        startsWith('<conversation_checkpoint>'),
      );
      final cpText = joined(checkpointed);
      expect(cpText, contains('CHECKPOINT SUMMARY'));
      expect(cpText, isNot(contains('hello earlier')));
      expect(cpText, isNot(contains('video secret prompt')));
      expect(cpText, contains('latest question'));
      expect(cpText, contains('latest answer'));
    },
  );

  testWidgets('ChatTurnService (voice) excludes video turns via ChatService', (
    tester,
  ) async {
    await pumpContext(tester);
    final seed = await _seedServiceConversation(service);
    final messages = service.getMessages(seed.conversation.id);
    final turnService = ChatTurnService(chatService: service);
    final out = turnService.buildApiMessages(
      conversation: seed.conversation,
      messages: messages,
      versionSelections: const <String, int>{},
    );
    final text = out.map((m) => '${m['content'] ?? ''}').join('\n');
    expect(text, contains('hello earlier'));
    expect(text, contains('latest answer'));
    expect(text, isNot(contains('video secret prompt')));
  });

  testWidgets('ContextUsageService excludes video turns from the ring', (
    tester,
  ) async {
    await pumpContext(tester);
    final seed = await _seedServiceConversation(service);
    final messages = service.getMessages(seed.conversation.id);
    final excluded = service
        .getVideoTurnMessageIds(seed.conversation.id)
        .allIds;

    ContextUsageSnapshot usage(
      List<ChatMessage> raw,
      Set<String> excludedIds,
    ) => computeContextUsage(
      rawMessages: raw,
      versionSelections: const <String, int>{},
      truncateIndex: -1,
      compactBeforeIndex: -1,
      enableAutoCompaction: false,
      learnedWindowTokens: null,
      catalogWindowTokens: 100000,
      userWindowTokens: null,
      currentModelId: 'model-a',
      currentProviderKey: 'p1',
      streamingMessageId: null,
      collapseVersions: (items, selections) =>
          collapseMessageVersions(items, selections),
      estimateMessageTokens: (m) => m.content.length,
      estimateCompactedHeadTokens: (head) =>
          head.fold<int>(0, (sum, m) => sum + m.content.length),
      excludedMessageIds: excludedIds,
    );

    final filtered = usage(messages, excluded);
    final expected = usage(
      messages.where((m) => !excluded.contains(m.id)).toList(),
      const <String>{},
    );
    expect(filtered.usedTokens, expected.usedTokens);
    expect(filtered.usedTokens, isNot(0));
    expect(filtered.maxTokens, 100000);

    final unfiltered = usage(messages, const <String>{});
    expect(unfiltered.usedTokens, greaterThan(filtered.usedTokens));
  });

  testWidgets(
    'TurnRangePlanner ignores video turns and never anchors on them',
    (tester) async {
      await pumpContext(tester);
      final seed = await _seedServiceConversation(service);
      final messages = service.getMessages(seed.conversation.id);
      final excluded = service
          .getVideoTurnMessageIds(seed.conversation.id)
          .allIds;

      final result = TurnRangePlanner.plan(
        rawMessages: messages,
        versionSelections: const <String, int>{},
        conversation: seed.conversation,
        checkpoints: const <ContextCheckpoint>[],
        keepTurns: 1,
        windowTokens: 200000,
        estimateMessageTokens: (m) => m.content.length,
        hasToolEvents: (_) => false,
        isPendingTool: (_) => false,
        readEvents: (_) => const <Map<String, dynamic>>[],
        excludedMessageIds: excluded,
      );
      final plan = result.plan!;
      final videoIds = <String>{seed.uv.id, seed.av.id};
      final sourceIds = plan.sourceMessages.map((m) => m.id).toSet();
      final retainedIds = plan.retainedMessages.map((m) => m.id).toSet();
      expect(sourceIds.intersection(videoIds), isEmpty);
      expect(retainedIds.intersection(videoIds), isEmpty);
      expect(sourceIds, <String>{seed.u0.id, seed.a0.id});
      expect(retainedIds, <String>{seed.u1.id, seed.a1.id});
      expect(plan.sourceStartGroupId, 'g0');
      expect(plan.sourceEndGroupId, 'g1');
      expect(plan.keepFromGroupId, 'g4');
      expect(plan.retainedTailGroupIds, isNot(contains('g2')));
      expect(plan.retainedTailGroupIds, isNot(contains('g3')));
      expect(plan.retainedTailGroupIds, <String>['g4', 'g5']);
    },
  );

  testWidgets(
    'unfiltered projection (timeline / cost) still includes video turns',
    (tester) async {
      await pumpContext(tester);
      final seed = await _seedServiceConversation(service);
      final messages = service.getMessages(seed.conversation.id);

      final timeline = collapseMessageVersions(messages, const <String, int>{});
      expect(
        timeline.map((m) => m.id),
        containsAll(<String>[seed.uv.id, seed.av.id]),
      );

      final projected = projectContext(
        messages: messages,
        versionSelections: const <String, int>{},
        conversation: seed.conversation,
        checkpoints: const <ContextCheckpoint>[],
      );
      expect(
        projected.collapsed.map((m) => m.id),
        containsAll(<String>[seed.uv.id, seed.av.id]),
      );

      // Excluding through the shared option removes both ids.
      final filtered = projectContext(
        messages: messages,
        versionSelections: const <String, int>{},
        conversation: seed.conversation,
        checkpoints: const <ContextCheckpoint>[],
        excludedMessageIds: <String>{seed.uv.id, seed.av.id},
      );
      expect(filtered.collapsed.map((m) => m.id), isNot(contains(seed.uv.id)));
      expect(filtered.collapsed.map((m) => m.id), isNot(contains(seed.av.id)));
    },
  );

  testWidgets('RecentChatsToolHandler read and search exclude video turns', (
    tester,
  ) async {
    await pumpContext(tester);
    final seed = await _seedServiceConversation(service, title: 'Reference');

    final readRaw = await RecentChatsToolHandler.handle(
      RecentChatsTools.read,
      <String, dynamic>{'conversation_id': seed.conversation.id},
      chatService: service,
      assistantId: 'a1',
      currentConversationId: 'current',
    );
    final read = _payload(readRaw);
    final contents = (read['messages'] as List)
        .cast<Map>()
        .map((m) => m['content'] as String)
        .toList();
    expect(contents, contains('hello earlier'));
    expect(contents, contains('latest answer'));
    expect(contents.any((c) => c.contains('video secret prompt')), isFalse);

    final searchRaw = await RecentChatsToolHandler.handle(
      RecentChatsTools.search,
      <String, dynamic>{'query': 'video secret'},
      chatService: service,
      assistantId: 'a1',
      currentConversationId: 'current',
    );
    final search = _payload(searchRaw);
    expect(search['count'], 0);
    expect(search['results'], isEmpty);

    final alphaRaw = await RecentChatsToolHandler.handle(
      RecentChatsTools.search,
      <String, dynamic>{'query': 'hello earlier'},
      chatService: service,
      assistantId: 'a1',
      currentConversationId: 'current',
    );
    final alpha = _payload(alphaRaw);
    expect(alpha['count'], 1);
  });

  testWidgets(
    'markConversationSummaryEdited anchors on the last visible message',
    (tester) async {
      await pumpContext(tester);
      final conversation = await service.createConversation(
        title: 'Anchor',
        assistantId: 'a1',
      );
      await service.addMessage(
        conversationId: conversation.id,
        role: 'user',
        content: 'visible question',
        groupId: 'gq',
      );
      final lastVisible = await service.addMessage(
        conversationId: conversation.id,
        role: 'assistant',
        content: 'visible answer',
        groupId: 'ga',
      );
      final uv = await service.addMessage(
        conversationId: conversation.id,
        role: 'user',
        content: 'video prompt at the end',
        groupId: 'gvq',
      );
      final av = await service.addMessage(
        conversationId: conversation.id,
        role: 'assistant',
        content: '',
        groupId: 'gva',
        modelId: _model,
        providerId: 'ark',
      );
      await service.upsertVideoGenerationPart(
        assistantMessageId: av.id,
        argumentsJson: encodeVideoGenerationArguments(
          prompt: 'video prompt at the end',
          providerKey: 'ark',
          modelId: _model,
          options: const VideoGenerationOptions(mode: 'text'),
        ),
        metadataJson: jsonEncode(
          VideoGenerationJobMetadata(
            jobId: 'job-anchor',
            jobState: VideoJobState.succeeded,
            providerKey: 'ark',
            modelId: _model,
            userMessageId: uv.id,
            createdAtMs: 1,
            updatedAtMs: 2,
          ).toJson(),
        ),
        status: kPartStatusCompleted,
        content: jsonEncode(<String, dynamic>{'path': '/videos/anchor.mp4'}),
      );
      await tester.runAsync(() async {
        await service.updateConversationSummary(
          conversation.id,
          'hand edited summary',
          0,
          notify: false,
        );
        await service.markConversationSummaryEdited(conversation.id);
      });
      final anchor = await tester.runAsync(
        () => RecentChatsSnapshotStore.instance.loadAnchor(conversation.id),
      );
      expect(anchor, isNotNull);
      expect(anchor!.lastCoveredGroupId, lastVisible.groupId ?? lastVisible.id);
      expect(anchor.lastCoveredGroupId, isNot(av.groupId ?? av.id));
    },
  );

  testWidgets('ConversationMentions ignores @conv tokens in video turns', (
    tester,
  ) async {
    await pumpContext(tester);
    final seed = await _seedServiceConversation(service);
    final messages = service.getMessages(seed.conversation.id);
    final excluded = service
        .getVideoTurnMessageIds(seed.conversation.id)
        .allIds;
    final conversations = <Conversation>[
      seed.conversation,
      Conversation(id: 'other', title: 'Other chat', assistantId: 'a1'),
    ];
    final resolution = resolveConversationMentionRefs(
      messages: messages,
      conversations: conversations,
      versionSelections: const <String, int>{},
      assistantId: 'a1',
      currentConversationId: seed.conversation.id,
      excludedMessageIds: excluded,
    );
    expect(resolution.refs.any((r) => r.title == 'Other chat'), isFalse);
    expect(resolution.stripInfos.any((s) => s.title == 'Other chat'), isFalse);

    // Control: without exclusion the video prompt token resolves.
    final unfiltered = resolveConversationMentionRefs(
      messages: messages,
      conversations: conversations,
      versionSelections: const <String, int>{},
      assistantId: 'a1',
      currentConversationId: seed.conversation.id,
    );
    expect(unfiltered.refs.any((r) => r.title == 'Other chat'), isTrue);
  });

  testWidgets('RecentChatsService digest transcript excludes video turns', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'assistants_v1': jsonEncode(<Map<String, dynamic>>[
        const Assistant(
          id: 'a1',
          name: 'Assistant',
          enableRecentChatsReference: true,
        ).toJson(),
      ]),
      'current_assistant_id_v1': 'a1',
    });
    final assistants = AssistantProvider();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    expect(assistants.currentAssistant?.id, 'a1');

    final settings = _FakeDigestSettings();
    late BuildContext ctx;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
          ChangeNotifierProvider<AssistantProvider>.value(value: assistants),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              ctx = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    final captured = <String>[];
    ChatApiService.debugClientFactory = (config) => MockClient((request) async {
      captured.add(request.body);
      return http.Response(
        jsonEncode(<String, dynamic>{
          'choices': <Map<String, dynamic>>[
            <String, dynamic>{
              'message': <String, dynamic>{'content': 'short digest'},
            },
          ],
        }),
        200,
        headers: <String, String>{'content-type': 'application/json'},
      );
    });

    final seed = await _seedServiceConversation(service, title: 'Digest');
    final digestService = RecentChatsService(
      chatService: service,
      contextProvider: ctx,
    );
    final outcome = await tester.runAsync(
      () => digestService.generateDigest(seed.conversation.id),
    );
    expect(outcome, RecentChatsDigestOutcome.generated);
    expect(captured, isNotEmpty);
    final body = captured.join('\n');
    expect(body, contains('hello earlier'));
    expect(body, contains('latest answer'));
    expect(body, isNot(contains('video secret prompt')));
    expect(
      service.getConversation(seed.conversation.id)?.summary,
      'short digest',
    );
  });
}
