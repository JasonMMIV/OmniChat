// Send routing: an active video-output model bypasses the text pipeline
// (no @profile delegation / AI Team / stream), submitTurn owns the part and a
// failed submit rolls back both messages. Regenerate creates a new turn pair.

import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:provider/provider.dart';

import 'package:OmniChat/core/models/assistant.dart';
import 'package:OmniChat/core/models/chat_input_data.dart';
import 'package:OmniChat/core/models/chat_message.dart';
import 'package:OmniChat/core/models/conversation.dart';
import 'package:OmniChat/core/providers/assistant_provider.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/chat/chat_service.dart';
import 'package:OmniChat/core/services/chat/storage/message_part_codec.dart';
import 'package:OmniChat/core/services/chat/storage/sqlite_chat_storage.dart';
import 'package:OmniChat/core/services/file/generated_video_store.dart';
import 'package:OmniChat/core/services/video/video_job_manager.dart';
import 'package:OmniChat/core/services/video/video_model_capabilities.dart';
import 'package:OmniChat/core/services/video/video_result_fetcher.dart';
import 'package:OmniChat/features/home/controllers/chat_actions.dart';
import 'package:OmniChat/features/home/controllers/chat_controller.dart';
import 'package:OmniChat/features/home/controllers/generation_controller.dart';
import 'package:OmniChat/features/home/controllers/stream_controller.dart';
import 'package:OmniChat/features/home/services/message_builder_service.dart';
import 'package:OmniChat/features/home/services/message_generation_service.dart';
import 'package:OmniChat/l10n/app_localizations.dart';

class _RoutingSettings extends ChangeNotifier implements SettingsProvider {
  _RoutingSettings(
    this._configs, {
    this.currentModelProvider,
    this.currentModelId,
  });

  final Map<String, ProviderConfig> _configs;

  @override
  final String? currentModelProvider;

  @override
  final String? currentModelId;

  @override
  Map<String, ProviderConfig> get providerConfigs =>
      Map<String, ProviderConfig>.unmodifiable(_configs);

  @override
  ProviderConfig getProviderConfig(String key, {String? defaultName}) {
    final cfg = _configs[key];
    if (cfg == null) throw StateError('missing provider $key');
    return cfg;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RoutingAssistants extends ChangeNotifier implements AssistantProvider {
  _RoutingAssistants(this._assistant);

  final Assistant _assistant;

  @override
  Assistant? get currentAssistant => _assistant;

  @override
  Assistant? getById(String id) => id == _assistant.id ? _assistant : null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SuspendAdapter implements VideoGenerationAdapter {
  int createCalls = 0;
  int cancelCalls = 0;

  @override
  Future<VideoTaskHandle> createTask(
    VideoTaskRequest request, {
    required CancelToken cancelToken,
  }) async {
    createCalls++;
    return VideoTaskHandle(
      providerKey: request.providerKey,
      modelId: request.modelId,
      taskId: 'task-$createCalls',
      baseUrl: 'https://ark.cn-beijing.volces.com',
    );
  }

  @override
  Future<VideoTaskSnapshot> queryTask(
    VideoTaskHandle handle, {
    required CancelToken cancelToken,
  }) async => const VideoTaskSnapshot(
    status: VideoRemoteStatus.running,
    rawStatus: 'running',
  );

  @override
  Future<VideoCancelResult> cancelTask(VideoTaskHandle handle) async {
    cancelCalls++;
    return VideoCancelResult.localOnly;
  }
}

ProviderConfig _arkCfg({
  List<String> models = const <String>['seedance-2-5', 'seedance-2-5-i2v'],
  bool enabled = true,
}) => ProviderConfig(
  id: 'ark',
  enabled: enabled,
  name: 'Ark',
  apiKey: 'secret-key',
  baseUrl: 'https://ark.cn-beijing.volces.com',
  providerType: ProviderKind.openai,
  models: models,
);

const _l10nDelegates = AppLocalizations.localizationsDelegates;
const _supportedLocales = AppLocalizations.supportedLocales;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late SqliteChatStorage storage;
  late ChatService chatService;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('omnichat_video_route_');
    Hive.init(tempDir.path);
    storage = SqliteChatStorage(
      directory: Directory('${tempDir.path}/chat')..createSync(),
      appVersion: 'test',
      background: false,
    );
    chatService = ChatService(storage: storage);
    await chatService.init();
  });

  tearDown(() async {
    await chatService.close();
    await Hive.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<
    ({
      ChatActions actions,
      ChatController chatController,
      StreamController streamController,
      VideoJobManager manager,
    })
  >
  buildActions(
    WidgetTester tester, {
    required ProviderConfig settingsConfig,
    String? currentProvider = 'ark',
    String? currentModelId = 'seedance-2-5',
    ProviderConfig Function(String key)? managerLookup,
  }) async {
    final settings = _RoutingSettings(
      <String, ProviderConfig>{settingsConfig.id: settingsConfig},
      currentModelProvider: currentProvider,
      currentModelId: currentModelId,
    );
    final assistants = _RoutingAssistants(
      const Assistant(id: 'a1', name: 'Assistant'),
    );
    addTearDown(settings.dispose);
    addTearDown(assistants.dispose);

    late BuildContext ctx;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
          ChangeNotifierProvider<AssistantProvider>.value(value: assistants),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: _l10nDelegates,
          supportedLocales: _supportedLocales,
          home: Builder(
            builder: (context) {
              ctx = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    final chatController = ChatController(chatService: chatService);
    final streamController = StreamController(
      chatService: chatService,
      onStateChanged: () {},
      getSettingsProvider: () => settings,
      getCurrentConversationId: () => chatController.currentConversation?.id,
    );
    final builder = MessageBuilderService(
      chatService: chatService,
      contextProvider: ctx,
    );
    final generationController = GenerationController(
      chatService: chatService,
      chatController: chatController,
      streamController: streamController,
      messageBuilderService: builder,
      contextProvider: ctx,
      onStateChanged: () {},
      getTitleForLocale: (_) => 'New Chat',
    );
    final generationService = MessageGenerationService(
      chatService: chatService,
      messageBuilderService: builder,
      generationController: generationController,
      streamController: streamController,
      contextProvider: ctx,
    );
    final actions = ChatActions(
      chatService: chatService,
      chatController: chatController,
      streamController: streamController,
      generationController: generationController,
      messageGenerationService: generationService,
      contextProvider: ctx,
    );
    final adapter = _SuspendAdapter();
    final manager = VideoJobManager(
      chatService: chatService,
      providerConfigLookup:
          managerLookup ?? (key) => settings.getProviderConfig(key),
      adapter: adapter,
      resultFetcher: VideoResultFetcher(),
      store: GeneratedVideoStore(directory: '${tempDir.path}/videos'),
      initialPollDelay: const Duration(minutes: 1),
      maxPollDelay: const Duration(minutes: 1),
    );
    addTearDown(() {
      chatController.dispose();
      streamController.dispose();
    });
    return (
      actions: actions,
      chatController: chatController,
      streamController: streamController,
      manager: manager,
    );
  }

  testWidgets(
    'video model send bypasses @profile and creates one turn with one part',
    (tester) async {
      final env = await buildActions(tester, settingsConfig: _arkCfg());
      final conversation = await chatService.createConversation(title: 'Video');

      final result = await env.actions.sendMessage(
        input: const ChatInputData(text: '@coder draw a fox running'),
        conversation: conversation,
      );
      expect(result.success, isTrue);
      expect(result.assistantMessage, isNotNull);
      expect(env.chatController.isCurrentConversationLoading, isFalse);

      final messages = chatService.getMessages(conversation.id);
      expect(messages, hasLength(2));
      final user = messages.firstWhere((m) => m.role == 'user');
      final assistant = messages.firstWhere((m) => m.role == 'assistant');
      expect(user.content, contains('@coder draw a fox running'));
      expect(assistant.content, '');
      expect(assistant.isStreaming, isFalse);
      expect(assistant.id, result.assistantMessage!.id);

      final parts = await chatService.videoPartsForMessages(<String>[
        assistant.id,
      ]);
      expect(parts, hasLength(1));
      final part = parts.single;
      expect(part.prompt, '@coder draw a fox running');
      expect(part.providerKey, 'ark');
      expect(part.modelId, 'seedance-2-5');
      expect(part.userMessageId, user.id);
      expect(part.status, kPartStatusPending);
      expect(part.options.mode, 'text');
      // No delegating subagent card or tool parts were created.
      await chatService.ensureToolEventsLoaded(<String>[assistant.id]);
      expect(chatService.getToolEvents(assistant.id), isEmpty);

      await tester.pump();
      await env.manager.cancelAll();
      env.manager.dispose();
    },
  );

  testWidgets('video input validation failure creates no messages', (
    tester,
  ) async {
    final env = await buildActions(
      tester,
      settingsConfig: _arkCfg(),
      currentModelId: 'seedance-2-5-i2v',
    );
    final conversation = await chatService.createConversation(title: 'Video');

    final result = await env.actions.sendMessage(
      input: const ChatInputData(text: 'animate this'),
      conversation: conversation,
    );
    expect(result.success, isFalse);
    expect(result.errorMessage, 'video_first_frame_required');
    expect(chatService.getMessages(conversation.id), isEmpty);
    expect(env.chatController.messages, isEmpty);
  });

  testWidgets('disabled video model returns video_model_unavailable', (
    tester,
  ) async {
    final env = await buildActions(
      tester,
      settingsConfig: _arkCfg(enabled: false),
    );
    final conversation = await chatService.createConversation(title: 'Video');
    final result = await env.actions.sendMessage(
      input: const ChatInputData(text: 'hello'),
      conversation: conversation,
    );
    expect(result.success, isFalse);
    expect(result.errorMessage, 'video_model_unavailable');
    expect(chatService.getMessages(conversation.id), isEmpty);
  });

  testWidgets('missing active model returns no_model', (tester) async {
    final env = await buildActions(
      tester,
      settingsConfig: _arkCfg(),
      currentProvider: null,
      currentModelId: null,
    );
    final conversation = await chatService.createConversation(title: 'Video');
    final result = await env.actions.sendMessage(
      input: const ChatInputData(text: 'hello'),
      conversation: conversation,
    );
    expect(result.success, isFalse);
    expect(result.errorMessage, 'no_model');
  });

  testWidgets('submitTurn failure rolls back both messages', (tester) async {
    // The settings model is valid, but the job manager can no longer resolve
    // the provider/model (simulating a stale config at submit time).
    final staleCfg = _arkCfg(models: const <String>['gpt-4o']);
    final env = await buildActions(
      tester,
      settingsConfig: _arkCfg(),
      managerLookup: (_) => staleCfg,
    );
    final conversation = await chatService.createConversation(title: 'Video');
    // The rollback path deletes messages, which touches the Hive mention
    // sidecar; run it on the real event loop so the box write can complete.
    final result = await tester.runAsync(
      () => env.actions.sendMessage(
        input: const ChatInputData(text: 'a red fox'),
        conversation: conversation,
      ),
    );
    expect(result, isNotNull);
    expect(result!.success, isFalse);
    expect(result.errorMessage, 'model_unavailable');
    expect(chatService.getMessages(conversation.id), isEmpty);
    expect(env.chatController.messages, isEmpty);
  });

  testWidgets(
    'regenerateVideoTurn creates a new user+assistant turn pair and part',
    (tester) async {
      final env = await buildActions(tester, settingsConfig: _arkCfg());
      final conversation = await chatService.createConversation(title: 'Video');
      final oldUser = await chatService.addMessage(
        conversationId: conversation.id,
        role: 'user',
        content: 'old prompt',
      );
      final oldAssistant = await chatService.addMessage(
        conversationId: conversation.id,
        role: 'assistant',
        content: '',
        modelId: 'seedance-2-5',
        providerId: 'ark',
      );
      await chatService.upsertVideoGenerationPart(
        assistantMessageId: oldAssistant.id,
        argumentsJson: encodeVideoGenerationArguments(
          prompt: 'old prompt',
          providerKey: 'ark',
          modelId: 'seedance-2-5',
          options: const VideoGenerationOptions(
            aspectRatio: '9:16',
            durationSec: 10,
            resolution: '720p',
            mode: 'text',
          ),
        ),
        metadataJson: jsonEncode(
          VideoGenerationJobMetadata(
            jobId: 'job-old',
            jobState: VideoJobState.failed,
            providerKey: 'ark',
            modelId: 'seedance-2-5',
            userMessageId: oldUser.id,
            assistantMessageId: oldAssistant.id,
            createdAtMs: 1,
            updatedAtMs: 2,
            error: const VideoGenerationError(
              code: 'video_timeout',
              retryable: true,
            ),
          ).toJson(),
        ),
        status: kPartStatusInterrupted,
      );
      final oldPart = chatService.getVideoGenerationPart(oldAssistant.id)!;

      final result = await env.actions.regenerateVideoTurn(
        conversation: conversation,
        part: oldPart,
      );
      expect(result.success, isTrue);
      final messages = chatService.getMessages(conversation.id);
      expect(messages, hasLength(4));
      final newAssistant = result.assistantMessage!;
      expect(newAssistant.id, isNot(oldAssistant.id));
      expect(messages.any((m) => m.id == oldUser.id), isTrue);
      expect(messages.any((m) => m.id == oldAssistant.id), isTrue);

      final newParts = await chatService.videoPartsForMessages(<String>[
        newAssistant.id,
      ]);
      expect(newParts, hasLength(1));
      final newPart = newParts.single;
      expect(newPart.prompt, 'old prompt');
      expect(newPart.modelId, 'seedance-2-5');
      expect(newPart.options.aspectRatio, '9:16');
      expect(newPart.options.durationSec, 10);
      expect(newPart.options.resolution, '720p');
      expect(newPart.options.mode, 'text');
      expect(newPart.userMessageId, isNot(oldUser.id));

      // The old turn and its part stay untouched.
      final stillOld = chatService.getVideoGenerationPart(oldAssistant.id)!;
      expect(stillOld.jobState, VideoJobState.failed);
      expect(stillOld.error?.code, 'video_timeout');

      await tester.pump();
      await env.manager.cancelAll();
      env.manager.dispose();
    },
  );

  testWidgets(
    'regenerateVideoTurn reports unavailable model without creating messages',
    (tester) async {
      final env = await buildActions(
        tester,
        settingsConfig: _arkCfg(),
        // Current model differs from the part's model; regeneration must use
        // the part's stored config, not the active selection.
        currentModelId: 'seedance-2-5',
      );
      final conversation = await chatService.createConversation(title: 'Video');
      final user = await chatService.addMessage(
        conversationId: conversation.id,
        role: 'user',
        content: 'prompt',
      );
      final assistant = await chatService.addMessage(
        conversationId: conversation.id,
        role: 'assistant',
        content: '',
      );
      await chatService.upsertVideoGenerationPart(
        assistantMessageId: assistant.id,
        argumentsJson: encodeVideoGenerationArguments(
          prompt: 'prompt',
          providerKey: 'gone-provider',
          modelId: 'seedance-2-5',
          options: const VideoGenerationOptions(mode: 'text'),
        ),
        metadataJson: jsonEncode(
          VideoGenerationJobMetadata(
            jobId: 'job-x',
            jobState: VideoJobState.failed,
            providerKey: 'gone-provider',
            modelId: 'seedance-2-5',
            userMessageId: user.id,
            createdAtMs: 1,
            updatedAtMs: 2,
          ).toJson(),
        ),
        status: kPartStatusInterrupted,
      );
      final part = chatService.getVideoGenerationPart(assistant.id)!;
      final result = await env.actions.regenerateVideoTurn(
        conversation: conversation,
        part: part,
      );
      expect(result.success, isFalse);
      expect(result.errorMessage, 'video_model_unavailable');
      expect(chatService.getMessages(conversation.id), hasLength(2));
    },
  );
}
