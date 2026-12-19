// VideoJobManager tests with a fake adapter, fake fetcher and real SQLite
// ChatService. Poll delays are injected so the suite runs in milliseconds.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/api/stream_cancellation.dart';
import 'package:OmniChat/core/services/chat/chat_service.dart';
import 'package:OmniChat/core/services/chat/storage/message_part_codec.dart';
import 'package:OmniChat/core/services/chat/storage/sqlite_chat_storage.dart';
import 'package:OmniChat/core/services/file/generated_video_store.dart';
import 'package:OmniChat/core/services/video/video_job_manager.dart';
import 'package:OmniChat/core/services/video/video_model_capabilities.dart';
import 'package:OmniChat/core/services/video/video_result_fetcher.dart';

const String _defaultModel = 'doubao-seedance-2-5-260628';
const List<String> _models = <String>[
  _defaultModel,
  'seedance-2-5-flash',
  'seedance-2-5-i2v',
  'seedance-2-0',
];

Uint8List _mp4() => Uint8List.fromList(<int>[
  0x00,
  0x00,
  0x00,
  0x18,
  0x66,
  0x74,
  0x79,
  0x70,
  0x69,
  0x73,
  0x6F,
  0x6D,
  ...List<int>.filled(24, 0x05),
]);

Uint8List _png() => img.encodePng(img.Image(width: 4, height: 4));

ProviderConfig _arkConfig() => ProviderConfig(
  id: 'ark',
  enabled: true,
  name: 'Ark',
  apiKey: 'secret-key',
  baseUrl: 'https://ark.cn-beijing.volces.com',
  providerType: ProviderKind.openai,
  models: _models,
);

class _FakeAdapter implements VideoGenerationAdapter {
  int createCalls = 0;
  int queryCalls = 0;
  int cancelCalls = 0;
  final List<VideoTaskRequest> requests = <VideoTaskRequest>[];
  final List<VideoTaskHandle> cancelledHandles = <VideoTaskHandle>[];

  Future<VideoTaskHandle> Function(VideoTaskRequest request, CancelToken token)?
  onCreate;
  Future<VideoTaskSnapshot> Function(VideoTaskHandle handle, CancelToken token)?
  onQuery;
  Future<VideoCancelResult> Function(VideoTaskHandle handle)? onCancel;

  @override
  Future<VideoTaskHandle> createTask(
    VideoTaskRequest request, {
    required CancelToken cancelToken,
  }) {
    createCalls++;
    requests.add(request);
    final handler = onCreate;
    if (handler != null) return handler(request, cancelToken);
    return Future<VideoTaskHandle>.value(
      VideoTaskHandle(
        providerKey: request.providerKey,
        modelId: request.modelId,
        taskId: 'task-$createCalls',
        baseUrl: 'https://ark.cn-beijing.volces.com',
      ),
    );
  }

  @override
  Future<VideoTaskSnapshot> queryTask(
    VideoTaskHandle handle, {
    required CancelToken cancelToken,
  }) {
    queryCalls++;
    final handler = onQuery;
    if (handler != null) return handler(handle, cancelToken);
    return Future<VideoTaskSnapshot>.value(
      const VideoTaskSnapshot(
        status: VideoRemoteStatus.succeeded,
        rawStatus: 'succeeded',
        videoUrl: 'https://ark.cn-beijing.volces.com/result/video.mp4',
      ),
    );
  }

  @override
  Future<VideoCancelResult> cancelTask(VideoTaskHandle handle) {
    cancelCalls++;
    cancelledHandles.add(handle);
    final handler = onCancel;
    if (handler != null) return handler(handle);
    return Future<VideoCancelResult>.value(VideoCancelResult.cancelledRemote);
  }
}

class _FakeFetcher extends VideoResultFetcher {
  int videoCalls = 0;
  int posterCalls = 0;
  final List<String> videoUrls = <String>[];
  bool failVideo = false;
  String failVideoCode = 'video_timeout';
  Uint8List? posterBytes = _png();
  Uint8List videoBytes = _mp4();
  Completer<void>? videoGate;

  @override
  Future<VideoDownloadResult> downloadVideo({
    required String url,
    required ProviderConfig cfg,
    required String targetPath,
    CancelToken? cancelToken,
    Set<http.Client>? activeClients,
    int maxBytes = VideoResultFetcher.maxVideoBytes,
  }) async {
    videoCalls++;
    videoUrls.add(url);
    final gate = videoGate;
    if (gate != null) await gate.future;
    if (cancelToken?.isCancelled == true) {
      throw const StreamCancelledException();
    }
    if (failVideo) {
      throw VideoTaskException(failVideoCode, 'simulated download failure');
    }
    final file = File(targetPath);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(videoBytes, flush: true);
    return VideoDownloadResult(
      path: targetPath,
      bytes: videoBytes.length,
      sha256: sha256.convert(videoBytes).toString(),
      contentType: 'video/mp4',
    );
  }

  @override
  Future<VideoDownloadResult> downloadPoster({
    required String url,
    required ProviderConfig cfg,
    required String targetPath,
    CancelToken? cancelToken,
    Set<http.Client>? activeClients,
    int maxBytes = VideoResultFetcher.maxPosterBytes,
  }) async {
    posterCalls++;
    final bytes = posterBytes;
    if (bytes == null) {
      throw const VideoTaskException('video_provider_failed', 'no poster');
    }
    final file = File(targetPath);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes, flush: true);
    return VideoDownloadResult(
      path: targetPath,
      bytes: bytes.length,
      sha256: sha256.convert(bytes).toString(),
      contentType: 'image/png',
    );
  }
}

class _CountingChatService extends ChatService {
  _CountingChatService({super.storage});

  final List<({String jobState, int? progress, String status})> writes =
      <({String jobState, int? progress, String status})>[];

  @override
  Future<void> upsertVideoGenerationPart({
    required String assistantMessageId,
    required String argumentsJson,
    required String metadataJson,
    required String status,
    String? content,
    bool notify = true,
    int? createdAtMs,
    int? updatedAtMs,
  }) async {
    final meta = VideoGenerationJobMetadata.fromJson(
      decodeJsonMap(metadataJson),
      fallbackMessageId: assistantMessageId,
      fallbackJobId: 'job',
    );
    writes.add((
      jobState: meta.jobState.wire,
      progress: meta.progress,
      status: status,
    ));
    return super.upsertVideoGenerationPart(
      assistantMessageId: assistantMessageId,
      argumentsJson: argumentsJson,
      metadataJson: metadataJson,
      status: status,
      content: content,
      notify: notify,
      createdAtMs: createdAtMs,
      updatedAtMs: updatedAtMs,
    );
  }
}

class _Clock {
  DateTime now = DateTime(2026, 12, 19, 12);
  DateTime call() => now;
}

class _Harness {
  _Harness({
    required this.root,
    required this.videoDir,
    required this.chatDir,
    required this.storage,
    required this.chatService,
    required this.adapter,
    required this.fetcher,
    required this.store,
    required this.manager,
    required this.clock,
    required this.cfg,
    this.counting,
  });

  final Directory root;
  final Directory videoDir;
  final Directory chatDir;
  final SqliteChatStorage storage;
  final ChatService chatService;
  final _FakeAdapter adapter;
  final _FakeFetcher fetcher;
  final GeneratedVideoStore store;
  final VideoJobManager manager;
  final _Clock clock;
  final ProviderConfig cfg;
  final _CountingChatService? counting;

  Future<void> dispose() async {
    manager.dispose();
    await chatService.close();
    await Future<void>.delayed(const Duration(milliseconds: 5));
    if (await root.exists()) {
      try {
        await root.delete(recursive: true);
      } catch (_) {}
    }
  }
}

Future<_Harness> _createHarness({
  int maxGlobalActive = 2,
  int perConversationActive = 1,
  Duration initialPollDelay = const Duration(milliseconds: 4),
  Duration maxPollDelay = const Duration(milliseconds: 8),
  Duration pollIncrement = const Duration(milliseconds: 1),
  Duration slowPollInterval = const Duration(milliseconds: 30),
  List<Duration> pollFailureBackoff = const <Duration>[
    Duration(milliseconds: 4),
    Duration(milliseconds: 6),
    Duration(milliseconds: 10),
  ],
  bool counting = false,
}) async {
  final root = await Directory.systemTemp.createTemp('omnichat_video_jm_');
  final videoDir = Directory(p.join(root.path, 'videos'));
  await videoDir.create(recursive: true);
  final chatDir = Directory(p.join(root.path, 'chat'));
  await chatDir.create(recursive: true);

  final storage = SqliteChatStorage(
    directory: chatDir,
    appVersion: 'test',
    background: false,
  );
  final ChatService chatService = counting
      ? _CountingChatService(storage: storage)
      : ChatService(storage: storage);
  await chatService.init();

  final adapter = _FakeAdapter();
  final fetcher = _FakeFetcher();
  final store = GeneratedVideoStore(directory: videoDir.path);
  final clock = _Clock();
  final cfg = _arkConfig();
  final manager = VideoJobManager(
    chatService: chatService,
    providerConfigLookup: (key) {
      if (key == 'ark') return cfg;
      throw StateError('unknown provider $key');
    },
    adapter: adapter,
    resultFetcher: fetcher,
    store: store,
    clock: clock.call,
    maxGlobalActive: maxGlobalActive,
    perConversationActive: perConversationActive,
    initialPollDelay: initialPollDelay,
    maxPollDelay: maxPollDelay,
    pollIncrement: pollIncrement,
    slowPollInterval: slowPollInterval,
    pollFailureBackoff: pollFailureBackoff,
  );

  return _Harness(
    root: root,
    videoDir: videoDir,
    chatDir: chatDir,
    storage: storage,
    chatService: chatService,
    adapter: adapter,
    fetcher: fetcher,
    store: store,
    manager: manager,
    clock: clock,
    cfg: cfg,
    counting: counting ? chatService as _CountingChatService : null,
  );
}

Future<({String conversationId, String userId, String assistantId})>
_createTurn(
  _Harness h, {
  String? conversationId,
  String prompt = 'a cat',
}) async {
  final convId =
      conversationId ??
      (await h.chatService.createConversation(title: 'Chat')).id;
  final user = await h.chatService.addMessage(
    conversationId: convId,
    role: 'user',
    content: prompt,
  );
  final assistant = await h.chatService.addMessage(
    conversationId: convId,
    role: 'assistant',
    content: '',
    modelId: _defaultModel,
    providerId: 'ark',
  );
  return (conversationId: convId, userId: user.id, assistantId: assistant.id);
}

Future<String> _submit(
  _Harness h,
  ({String conversationId, String userId, String assistantId}) turn, {
  String prompt = 'a cat',
  String modelId = _defaultModel,
  VideoGenerationOptions options = const VideoGenerationOptions(
    aspectRatio: '16:9',
    durationSec: 5,
    resolution: '720p',
    mode: 'text',
  ),
  List<VideoGenerationInput> inputs = const <VideoGenerationInput>[],
}) => h.manager.submitTurn(
  conversationId: turn.conversationId,
  userMessageId: turn.userId,
  assistantMessageId: turn.assistantId,
  providerKey: 'ark',
  modelId: modelId,
  prompt: prompt,
  options: options,
  inputs: inputs,
);

Future<VideoGenerationUIPart?> _partOf(_Harness h, String assistantId) async {
  final parts = await h.chatService.videoPartsForMessages(<String>[
    assistantId,
  ]);
  return parts.isEmpty ? null : parts.first;
}

Future<void> _waitUntil(
  FutureOr<bool> Function() check, {
  Duration timeout = const Duration(seconds: 8),
  String reason = 'condition',
}) async {
  final sw = Stopwatch()..start();
  while (true) {
    if (await check()) return;
    if (sw.elapsed > timeout) {
      fail('timed out waiting for $reason after $timeout');
    }
    await Future<void>.delayed(const Duration(milliseconds: 4));
  }
}

Future<void> _insertPendingPart(
  _Harness h, {
  required String assistantId,
  required String userMessageId,
  required VideoJobState state,
  String? taskId,
  String? resultPath,
  int? submittedAtMs,
  String prompt = 'pending prompt',
  String modelId = _defaultModel,
}) async {
  final nowMs = h.clock.now.millisecondsSinceEpoch;
  final meta = VideoGenerationJobMetadata(
    jobId: 'job-$assistantId',
    jobState: state,
    providerKey: 'ark',
    modelId: modelId,
    userMessageId: userMessageId,
    assistantMessageId: assistantId,
    taskId: taskId,
    createdAtMs: nowMs,
    updatedAtMs: nowMs,
    submittedAtMs: submittedAtMs,
    resultPath: resultPath,
  );
  await h.chatService.upsertVideoGenerationPart(
    assistantMessageId: assistantId,
    argumentsJson: encodeVideoGenerationArguments(
      prompt: prompt,
      providerKey: 'ark',
      modelId: modelId,
      options: const VideoGenerationOptions(
        aspectRatio: '16:9',
        durationSec: 5,
        resolution: '720p',
        mode: 'text',
      ),
    ),
    metadataJson: jsonEncode(meta.toJson()),
    status: kPartStatusPending,
    content: null,
    createdAtMs: nowMs,
    updatedAtMs: nowMs,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('submit + full flow', () {
    test(
      'submits, polls, downloads, saves poster and marks completed',
      () async {
        final h = await _createHarness();
        addTearDown(h.dispose);
        h.adapter.onQuery = (handle, token) async {
          if (h.adapter.queryCalls == 1) {
            return const VideoTaskSnapshot(
              status: VideoRemoteStatus.running,
              rawStatus: 'running',
              progress: 40,
            );
          }
          return const VideoTaskSnapshot(
            status: VideoRemoteStatus.succeeded,
            rawStatus: 'succeeded',
            videoUrl: 'https://ark.example.com/result/v.mp4',
            posterUrl: 'https://ark.example.com/result/cover.png',
            durationSec: '5',
            resolution: '720p',
            ratio: '16:9',
          );
        };

        final turn = await _createTurn(h, prompt: 'a cat');
        final jobId = await _submit(h, turn);
        expect(jobId, isNotEmpty);

        await _waitUntil(
          () async =>
              (await _partOf(h, turn.assistantId))?.jobState ==
              VideoJobState.succeeded,
          reason: 'job success',
        );

        final part = (await _partOf(h, turn.assistantId))!;
        expect(part.status, kPartStatusCompleted);
        expect(part.prompt, 'a cat');
        expect(part.providerKey, 'ark');
        expect(part.modelId, _defaultModel);
        expect(part.userMessageId, turn.userId);
        expect(part.taskId, 'task-1');
        expect(part.options.aspectRatio, '16:9');
        expect(part.options.durationSec, 5);
        expect(part.options.resolution, '720p');
        expect(part.options.modelName, _defaultModel);
        expect(part.jobId, jobId);
        expect(part.resultPath, isNotNull);
        expect(File(part.resultPath!).existsSync(), isTrue);
        expect(part.resultPath, startsWith(h.videoDir.path));
        expect(part.posterPath, isNotNull);
        expect(File(part.posterPath!).existsSync(), isTrue);
        expect(h.adapter.createCalls, 1);
        expect(h.adapter.queryCalls, 2);
        expect(h.fetcher.videoCalls, 1);
        expect(h.fetcher.posterCalls, 1);
        expect(
          h.manager.hasActiveVideoForConversation(turn.conversationId),
          isFalse,
        );
        expect(h.manager.hasCompletedUnseenVideo(turn.conversationId), isTrue);
        h.manager.markConversationVideoSeen(turn.conversationId);
        expect(h.manager.hasCompletedUnseenVideo(turn.conversationId), isFalse);

        // Remote URL is never persisted as the result.
        final stored = await h.chatService.videoGenerationPartsForConversation(
          turn.conversationId,
        );
        expect(stored.single.content, isNotNull);
        expect(stored.single.content, isNot(contains('https://')));
        final storedResult = (jsonDecode(stored.single.content!) as Map)
            .cast<String, dynamic>();
        expect(storedResult['path'], part.resultPath);
        expect(storedResult['posterPath'], part.posterPath);
        expect(storedResult['mime'], 'video/mp4');
      },
    );

    test(
      'validates before creating a part and throws VideoTaskException',
      () async {
        final h = await _createHarness();
        addTearDown(h.dispose);
        final turn = await _createTurn(h);

        Future<String> codeOf(Future<String> Function() action) async {
          try {
            await action();
            return 'ok';
          } on VideoTaskException catch (e) {
            return e.code;
          }
        }

        expect(
          await codeOf(() => _submit(h, turn, prompt: '   ')),
          'video_invalid_request',
        );
        expect(
          await codeOf(
            () => _submit(
              h,
              turn,
              prompt: 'x' * (kVideoDefaultMaxPromptChars + 1),
            ),
          ),
          'option_not_supported',
        );
        expect(
          await codeOf(
            () => _submit(
              h,
              turn,
              modelId: 'seedance-2-5-i2v',
              options: const VideoGenerationOptions(
                aspectRatio: '16:9',
                durationSec: 5,
                mode: 'frames',
              ),
            ),
          ),
          'video_first_frame_required',
        );
        expect(
          await codeOf(
            () => _submit(
              h,
              turn,
              modelId: 'seedance-2-5-flash',
              options: const VideoGenerationOptions(
                aspectRatio: '16:9',
                durationSec: 5,
                resolution: '1080p',
                mode: 'text',
              ),
            ),
          ),
          'option_not_supported',
        );
        expect(
          await codeOf(
            () => _submit(
              h,
              turn,
              inputs: <VideoGenerationInput>[
                VideoGenerationInput(
                  role: VideoSourceRole.firstFrame,
                  path: '${h.root.path}/missing.png',
                ),
              ],
            ),
          ),
          'video_invalid_request',
        );
        try {
          await h.manager.submitTurn(
            conversationId: turn.conversationId,
            userMessageId: turn.userId,
            assistantMessageId: turn.assistantId,
            providerKey: 'missing',
            modelId: _defaultModel,
            prompt: 'hi',
            options: const VideoGenerationOptions(mode: 'text'),
          );
          fail('expected throw');
        } on VideoTaskException catch (e) {
          expect(e.code, 'model_unavailable');
        }
        try {
          await h.manager.submitTurn(
            conversationId: turn.conversationId,
            userMessageId: turn.userId,
            assistantMessageId: turn.assistantId,
            providerKey: 'ark',
            modelId: 'gpt-4o',
            prompt: 'hi',
            options: const VideoGenerationOptions(mode: 'text'),
          );
          fail('expected throw');
        } on VideoTaskException catch (e) {
          expect(e.code, 'model_unavailable');
        }
        expect(await _partOf(h, turn.assistantId), isNull);
        expect(h.adapter.createCalls, 0);
      },
    );

    test(
      'write-ahead taskId is persisted before the first poll completes',
      () async {
        final h = await _createHarness();
        addTearDown(h.dispose);
        final queryGate = Completer<VideoTaskSnapshot>();
        h.adapter.onQuery = (handle, token) => queryGate.future;

        final turn = await _createTurn(h);
        await _submit(h, turn);
        await _waitUntil(
          () => h.adapter.queryCalls == 1,
          reason: 'first query in flight',
        );
        final during = (await _partOf(h, turn.assistantId))!;
        expect(during.taskId, 'task-1');
        expect(during.status, kPartStatusPending);
        expect(during.jobState, VideoJobState.remoteQueued);

        queryGate.complete(
          const VideoTaskSnapshot(
            status: VideoRemoteStatus.succeeded,
            rawStatus: 'succeeded',
            videoUrl: 'https://ark.example.com/v.mp4',
          ),
        );
        await _waitUntil(
          () async =>
              (await _partOf(h, turn.assistantId))?.jobState ==
              VideoJobState.succeeded,
          reason: 'success after gate',
        );
      },
    );

    test(
      'poster falls back to the local first frame when provider has none',
      () async {
        final h = await _createHarness();
        addTearDown(h.dispose);
        final firstPath = p.join(h.root.path, 'first.png');
        await File(firstPath).writeAsBytes(_png(), flush: true);
        final turn = await _createTurn(h);
        await _submit(
          h,
          turn,
          options: const VideoGenerationOptions(
            aspectRatio: 'adaptive',
            durationSec: 5,
            resolution: '720p',
            mode: 'frames',
          ),
          inputs: <VideoGenerationInput>[
            VideoGenerationInput(
              role: VideoSourceRole.firstFrame,
              path: firstPath,
            ),
          ],
        );
        await _waitUntil(
          () async =>
              (await _partOf(h, turn.assistantId))?.jobState ==
              VideoJobState.succeeded,
          reason: 'success',
        );
        final part = (await _partOf(h, turn.assistantId))!;
        expect(h.fetcher.posterCalls, 0);
        expect(part.posterPath, isNotNull);
        expect(File(part.posterPath!).existsSync(), isTrue);
        final bytes = await File(part.posterPath!).readAsBytes();
        expect(bytes[0], 0xFF);
        expect(bytes[1], 0xD8);
      },
    );
  });

  group('polling semantics', () {
    test('transient failures back off and then succeed', () async {
      final h = await _createHarness();
      addTearDown(h.dispose);
      var failures = 0;
      h.adapter.onQuery = (handle, token) async {
        if (failures < 2) {
          failures++;
          throw const VideoTaskException('video_timeout', 'flaky');
        }
        return const VideoTaskSnapshot(
          status: VideoRemoteStatus.succeeded,
          rawStatus: 'succeeded',
          videoUrl: 'https://ark.example.com/v.mp4',
        );
      };
      final turn = await _createTurn(h);
      await _submit(h, turn);
      await _waitUntil(
        () async =>
            (await _partOf(h, turn.assistantId))?.jobState ==
            VideoJobState.succeeded,
        reason: 'recovered success',
      );
      expect(h.adapter.queryCalls, 3);
      expect(h.adapter.createCalls, 1);
    });

    test(
      'four consecutive transient failures end interrupted (retryable)',
      () async {
        final h = await _createHarness();
        addTearDown(h.dispose);
        h.adapter.onQuery = (handle, token) async =>
            throw const VideoTaskException('video_timeout', 'down');
        final turn = await _createTurn(h);
        await _submit(h, turn);
        await _waitUntil(
          () async =>
              (await _partOf(h, turn.assistantId))?.jobState ==
              VideoJobState.interrupted,
          reason: 'poll failure terminal',
        );
        final part = (await _partOf(h, turn.assistantId))!;
        expect(h.adapter.queryCalls, 4);
        expect(part.taskId, 'task-1');
        expect(part.status, kPartStatusInterrupted);
        expect(part.error?.code, 'video_timeout');
        expect(part.error?.retryable, isTrue);
      },
    );

    test('Retry-After overrides the short backoff', () async {
      final h = await _createHarness();
      addTearDown(h.dispose);
      var failures = 0;
      h.adapter.onQuery = (handle, token) async {
        if (failures == 0) {
          failures++;
          throw const VideoTaskException(
            'video_rate_limit',
            'slow down',
            429,
            1,
          );
        }
        return const VideoTaskSnapshot(
          status: VideoRemoteStatus.succeeded,
          rawStatus: 'succeeded',
          videoUrl: 'https://ark.example.com/v.mp4',
        );
      };
      final turn = await _createTurn(h);
      await _submit(h, turn);
      await _waitUntil(() => h.adapter.queryCalls >= 1, reason: 'first query');
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(
        h.adapter.queryCalls,
        1,
        reason: 'the 1s Retry-After must win over the millisecond backoff',
      );
      await _waitUntil(
        () => h.adapter.queryCalls >= 2,
        timeout: const Duration(seconds: 3),
        reason: 'retry after Retry-After',
      );
      await _waitUntil(
        () async =>
            (await _partOf(h, turn.assistantId))?.jobState ==
            VideoJobState.succeeded,
        reason: 'success',
      );
    });

    test('five unknown statuses fail the job', () async {
      final h = await _createHarness();
      addTearDown(h.dispose);
      h.adapter.onQuery = (handle, token) async => const VideoTaskSnapshot(
        status: VideoRemoteStatus.unknown,
        rawStatus: 'mystery',
      );
      final turn = await _createTurn(h);
      await _submit(h, turn);
      await _waitUntil(
        () async =>
            (await _partOf(h, turn.assistantId))?.jobState ==
            VideoJobState.failed,
        reason: 'unknown terminal',
      );
      expect(h.adapter.queryCalls, 5);
      final part = (await _partOf(h, turn.assistantId))!;
      expect(part.error?.retryable, isFalse);
      expect(part.taskId, 'task-1');
    });

    test(
      '24h lifetime ends the task as task_expired without a query',
      () async {
        final h = await _createHarness();
        addTearDown(h.dispose);
        final nowMs = h.clock.now.millisecondsSinceEpoch;
        final turn = await _createTurn(h);
        await _insertPendingPart(
          h,
          assistantId: turn.assistantId,
          userMessageId: turn.userId,
          state: VideoJobState.remoteQueued,
          taskId: 'task-old',
          submittedAtMs: nowMs - const Duration(hours: 25).inMilliseconds,
        );
        await h.manager.start();
        await _waitUntil(
          () async =>
              (await _partOf(h, turn.assistantId))?.jobState ==
              VideoJobState.failed,
          reason: 'expired',
        );
        final part = (await _partOf(h, turn.assistantId))!;
        expect(part.error?.code, 'task_expired');
        expect(part.error?.retryable, isFalse);
        expect(part.taskId, 'task-old');
        expect(h.adapter.queryCalls, 0);
        expect(h.adapter.createCalls, 0);
      },
    );

    test('past 30 minutes polling switches to the slow interval', () async {
      final h = await _createHarness(
        initialPollDelay: const Duration(milliseconds: 4),
        slowPollInterval: const Duration(milliseconds: 180),
      );
      addTearDown(h.dispose);
      h.adapter.onQuery = (handle, token) async => const VideoTaskSnapshot(
        status: VideoRemoteStatus.running,
        rawStatus: 'running',
      );
      final nowMs = h.clock.now.millisecondsSinceEpoch;
      final turn = await _createTurn(h);
      await _insertPendingPart(
        h,
        assistantId: turn.assistantId,
        userMessageId: turn.userId,
        state: VideoJobState.running,
        taskId: 'task-slow',
        submittedAtMs: nowMs - const Duration(minutes: 31).inMilliseconds,
      );
      await h.manager.start();
      await _waitUntil(
        () => h.adapter.queryCalls >= 1,
        reason: 'immediate resume query',
      );
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(
        h.adapter.queryCalls,
        1,
        reason: 'slow poll interval must delay the next query',
      );
      await _waitUntil(
        () => h.adapter.queryCalls >= 2,
        timeout: const Duration(seconds: 2),
        reason: 'slow poll fired',
      );
      await h.manager.cancelForMessage(turn.assistantId);
    });

    test(
      'progress is persisted with throttling and state transitions only',
      () async {
        final h = await _createHarness(counting: true);
        addTearDown(h.dispose);
        final snapshots = <VideoTaskSnapshot>[
          const VideoTaskSnapshot(
            status: VideoRemoteStatus.running,
            rawStatus: 'running',
            progress: 10,
          ),
          const VideoTaskSnapshot(
            status: VideoRemoteStatus.running,
            rawStatus: 'running',
            progress: 11,
          ),
          const VideoTaskSnapshot(
            status: VideoRemoteStatus.running,
            rawStatus: 'running',
            progress: 20,
          ),
          const VideoTaskSnapshot(
            status: VideoRemoteStatus.succeeded,
            rawStatus: 'succeeded',
            videoUrl: 'https://ark.example.com/v.mp4',
            progress: 100,
          ),
        ];
        var index = 0;
        h.adapter.onQuery = (handle, token) async {
          final snap =
              snapshots[index < snapshots.length
                  ? index
                  : snapshots.length - 1];
          index++;
          return snap;
        };
        final turn = await _createTurn(h);
        await _submit(h, turn);
        await _waitUntil(
          () async =>
              (await _partOf(h, turn.assistantId))?.jobState ==
              VideoJobState.succeeded,
          reason: 'success',
        );
        final writes = h.counting!.writes;
        final persistedProgress = writes
            .map((w) => w.progress)
            .where((value) => value != null)
            .toList();
        expect(persistedProgress, contains(10));
        expect(persistedProgress, contains(20));
        expect(persistedProgress, contains(100));
        expect(
          persistedProgress,
          isNot(contains(11)),
          reason: 'progress under 5% and under 10s must not be persisted',
        );
        // Every persisted job state is a valid wire value and states move
        // monotonically into terminal completion.
        expect(writes.last.jobState, 'succeeded');
        expect(writes.last.status, kPartStatusCompleted);
        expect(
          writes.where((w) => w.jobState == 'running').length,
          lessThanOrEqualTo(3),
        );
      },
    );
  });

  group('queueing', () {
    test('same conversation keeps one active job and starts the next after it finishes', () async {
      final h = await _createHarness(perConversationActive: 1);
      addTearDown(h.dispose);
      var holdTask1 = true;
      h.adapter.onQuery = (handle, token) async {
        if (handle.taskId == 'task-1' && holdTask1) {
          return const VideoTaskSnapshot(
            status: VideoRemoteStatus.running,
            rawStatus: 'running',
          );
        }
        return const VideoTaskSnapshot(
          status: VideoRemoteStatus.succeeded,
          rawStatus: 'succeeded',
          videoUrl: 'https://ark.example.com/v.mp4',
        );
      };
      final conversation = await h.chatService.createConversation(title: 'C');
      final turn1 = await _createTurn(h, conversationId: conversation.id);
      final turn2 = await _createTurn(h, conversationId: conversation.id);
      await _submit(h, turn1);
      await _submit(h, turn2);
      await _waitUntil(
        () => h.adapter.createCalls == 1,
        reason: 'first create',
      );
      await _waitUntil(
        () async =>
            (await _partOf(h, turn1.assistantId))?.jobState ==
            VideoJobState.running,
        reason: 'first running',
      );
      expect(
        (await _partOf(h, turn2.assistantId))!.jobState,
        VideoJobState.localQueued,
      );
      expect(h.adapter.createCalls, 1);

      holdTask1 = false;
      await _waitUntil(
        () async =>
            (await _partOf(h, turn1.assistantId))?.jobState ==
                VideoJobState.succeeded &&
            (await _partOf(h, turn2.assistantId))?.jobState ==
                VideoJobState.succeeded,
        timeout: const Duration(seconds: 10),
        reason: 'both turns completed',
      );
      expect(h.adapter.createCalls, 2);
    });

    test('global active cap queues other conversations', () async {
      final h = await _createHarness(maxGlobalActive: 1);
      addTearDown(h.dispose);
      var hold = true;
      h.adapter.onQuery = (handle, token) async {
        if (handle.taskId == 'task-1' && hold) {
          return const VideoTaskSnapshot(
            status: VideoRemoteStatus.running,
            rawStatus: 'running',
          );
        }
        return const VideoTaskSnapshot(
          status: VideoRemoteStatus.succeeded,
          rawStatus: 'succeeded',
          videoUrl: 'https://ark.example.com/v.mp4',
        );
      };
      final convA = await h.chatService.createConversation(title: 'A');
      final convB = await h.chatService.createConversation(title: 'B');
      final turnA = await _createTurn(h, conversationId: convA.id);
      final turnB = await _createTurn(h, conversationId: convB.id);
      await _submit(h, turnA);
      await _submit(h, turnB);
      await _waitUntil(() => h.adapter.createCalls == 1, reason: 'one create');
      await _waitUntil(
        () async =>
            (await _partOf(h, turnA.assistantId))?.jobState ==
            VideoJobState.running,
        reason: 'A running',
      );
      expect(
        (await _partOf(h, turnB.assistantId))!.jobState,
        VideoJobState.localQueued,
      );
      expect(h.manager.activeConversationIds, contains(convA.id));
      hold = false;
      await _waitUntil(
        () async =>
            (await _partOf(h, turnB.assistantId))?.jobState ==
            VideoJobState.succeeded,
        timeout: const Duration(seconds: 10),
        reason: 'B completed',
      );
      expect(h.adapter.createCalls, 2);
    });

    test(
      'cancelling a locally queued job never posts to the provider',
      () async {
        final h = await _createHarness(perConversationActive: 1);
        addTearDown(h.dispose);
        var hold = true;
        h.adapter.onQuery = (handle, token) async {
          if (hold) {
            return const VideoTaskSnapshot(
              status: VideoRemoteStatus.running,
              rawStatus: 'running',
            );
          }
          return const VideoTaskSnapshot(
            status: VideoRemoteStatus.succeeded,
            rawStatus: 'succeeded',
            videoUrl: 'https://ark.example.com/v.mp4',
          );
        };
        final conv = await h.chatService.createConversation(title: 'C');
        final turn1 = await _createTurn(h, conversationId: conv.id);
        final turn2 = await _createTurn(h, conversationId: conv.id);
        await _submit(h, turn1);
        await _submit(h, turn2);
        await _waitUntil(
          () => h.adapter.createCalls == 1,
          reason: 'first create',
        );
        await _waitUntil(
          () async =>
              (await _partOf(h, turn1.assistantId))?.jobState ==
              VideoJobState.running,
          reason: 'first running',
        );
        await h.manager.cancelForMessage(turn2.assistantId);
        final cancelled = (await _partOf(h, turn2.assistantId))!;
        expect(cancelled.jobState, VideoJobState.cancelled);
        expect(cancelled.status, kPartStatusInterrupted);
        expect(cancelled.error?.code, 'video_cancelled');
        expect(h.adapter.createCalls, 1);
        expect(h.adapter.cancelCalls, 0);
        hold = false;
        await _waitUntil(
          () async =>
              (await _partOf(h, turn1.assistantId))?.jobState ==
              VideoJobState.succeeded,
          timeout: const Duration(seconds: 10),
          reason: 'turn1 completes without starting turn2',
        );
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(h.adapter.createCalls, 1);
      },
    );
  });

  group('cancel', () {
    test(
      'cancelling a remote job sends DELETE and stops future updates',
      () async {
        final h = await _createHarness();
        addTearDown(h.dispose);
        var hold = true;
        h.adapter.onQuery = (handle, token) async {
          if (hold) {
            return const VideoTaskSnapshot(
              status: VideoRemoteStatus.running,
              rawStatus: 'running',
            );
          }
          return const VideoTaskSnapshot(
            status: VideoRemoteStatus.succeeded,
            rawStatus: 'succeeded',
            videoUrl: 'https://ark.example.com/v.mp4',
          );
        };
        final turn = await _createTurn(h);
        await _submit(h, turn);
        await _waitUntil(
          () async =>
              (await _partOf(h, turn.assistantId))?.jobState ==
              VideoJobState.running,
          reason: 'running',
        );
        await h.manager.cancelForMessage(turn.userId);
        expect(h.adapter.cancelCalls, 1);
        expect(h.adapter.cancelledHandles.single.taskId, 'task-1');
        var part = (await _partOf(h, turn.assistantId))!;
        expect(part.jobState, VideoJobState.cancelled);
        expect(part.error?.code, 'video_cancelled');
        expect(h.manager.hasActiveVideoForMessage(turn.assistantId), isFalse);

        final queriesAtCancel = h.adapter.queryCalls;
        hold = false;
        await Future<void>.delayed(const Duration(milliseconds: 60));
        expect(h.adapter.queryCalls, queriesAtCancel);
        part = (await _partOf(h, turn.assistantId))!;
        expect(part.jobState, VideoJobState.cancelled);
      },
    );

    test('cancelling a submitting job without taskId cancels locally and best-effort remote', () async {
      final h = await _createHarness();
      addTearDown(h.dispose);
      final createGate = Completer<VideoTaskHandle>();
      h.adapter.onCreate = (request, token) => createGate.future;
      final turn = await _createTurn(h);
      await _submit(h, turn);
      await _waitUntil(
        () => h.adapter.createCalls == 1,
        reason: 'create started',
      );
      await h.manager.cancelForMessage(turn.assistantId);
      final cancelled = (await _partOf(h, turn.assistantId))!;
      expect(cancelled.jobState, VideoJobState.cancelled);
      expect(cancelled.taskId, isNull);
      expect(h.adapter.cancelCalls, 0);
      // Late provider acceptance triggers a best-effort remote cancel.
      createGate.complete(
        const VideoTaskHandle(
          providerKey: 'ark',
          modelId: _defaultModel,
          taskId: 'late-task',
          baseUrl: 'https://ark.cn-beijing.volces.com',
        ),
      );
      await _waitUntil(() => h.adapter.cancelCalls == 1, reason: 'late cancel');
      expect(h.adapter.cancelledHandles.single.taskId, 'late-task');
      final after = (await _partOf(h, turn.assistantId))!;
      expect(after.jobState, VideoJobState.cancelled);
      expect(after.taskId, isNull);
      expect(h.adapter.createCalls, 1);
    });

    test(
      'cancelForConversation and cancelAll cover every active job',
      () async {
        final h = await _createHarness();
        addTearDown(h.dispose);
        h.adapter.onQuery = (handle, token) async => const VideoTaskSnapshot(
          status: VideoRemoteStatus.running,
          rawStatus: 'running',
        );
        final conv1 = await h.chatService.createConversation(title: '1');
        final conv2 = await h.chatService.createConversation(title: '2');
        final t1 = await _createTurn(h, conversationId: conv1.id);
        final t2 = await _createTurn(h, conversationId: conv2.id);
        await _submit(h, t1);
        await _submit(h, t2);
        await _waitUntil(
          () => h.adapter.queryCalls >= 2,
          reason: 'both polling',
        );
        await h.manager.cancelForConversation(conv1.id);
        expect(
          (await _partOf(h, t1.assistantId))!.jobState,
          VideoJobState.cancelled,
        );
        expect(
          (await _partOf(h, t2.assistantId))!.jobState,
          isNot(VideoJobState.cancelled),
        );
        await h.manager.cancelAll();
        expect(
          (await _partOf(h, t2.assistantId))!.jobState,
          VideoJobState.cancelled,
        );
        expect(h.adapter.cancelCalls, 2);
        expect(h.manager.activeConversationIds, isEmpty);
      },
    );

    test('cancelling during download cleans the .part/result files', () async {
      final h = await _createHarness();
      addTearDown(h.dispose);
      final gate = Completer<void>();
      h.fetcher.videoGate = gate;
      final turn = await _createTurn(h);
      await _submit(h, turn);
      await _waitUntil(
        () async =>
            (await _partOf(h, turn.assistantId))?.jobState ==
            VideoJobState.downloading,
        reason: 'downloading state',
      );
      // Cancel while the download is blocked; release the gate afterwards.
      await h.manager.cancelForMessage(turn.assistantId);
      gate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      final part = (await _partOf(h, turn.assistantId))!;
      expect(part.jobState, VideoJobState.cancelled);
      expect(part.resultPath, isNull);
      final leftovers = h.videoDir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.contains('vid_'))
          .toList();
      expect(leftovers, isEmpty);
    });
  });

  group('download retry', () {
    test('download failure keeps taskId and retryDownload reuses it', () async {
      final h = await _createHarness();
      addTearDown(h.dispose);
      h.fetcher.failVideo = true;
      h.fetcher.failVideoCode = 'video_timeout';
      final turn = await _createTurn(h);
      await _submit(h, turn);
      await _waitUntil(
        () async =>
            (await _partOf(h, turn.assistantId))?.jobState ==
            VideoJobState.failed,
        reason: 'download failed',
      );
      var part = (await _partOf(h, turn.assistantId))!;
      expect(part.taskId, 'task-1');
      expect(part.error?.code, 'video_timeout');
      expect(part.resultPath, isNull);
      expect(h.adapter.createCalls, 1);
      expect(h.fetcher.videoCalls, 1);

      h.fetcher.failVideo = false;
      final ok = await h.manager.retryDownload(turn.assistantId);
      expect(ok, isTrue);
      await _waitUntil(
        () async =>
            (await _partOf(h, turn.assistantId))?.jobState ==
            VideoJobState.succeeded,
        reason: 'retry success',
      );
      part = (await _partOf(h, turn.assistantId))!;
      expect(part.resultPath, isNotNull);
      expect(File(part.resultPath!).existsSync(), isTrue);
      expect(h.adapter.createCalls, 1, reason: 'retry must not create a task');
      expect(h.adapter.queryCalls, greaterThanOrEqualTo(2));
      expect(h.fetcher.videoCalls, 2);
    });

    test(
      'retryDownload returns false without a taskId or active job',
      () async {
        final h = await _createHarness();
        addTearDown(h.dispose);
        final turn = await _createTurn(h);
        expect(await h.manager.retryDownload(turn.assistantId), isFalse);
        await _insertPendingPart(
          h,
          assistantId: turn.assistantId,
          userMessageId: turn.userId,
          state: VideoJobState.failed,
          taskId: null,
        );
        expect(await h.manager.retryDownload(turn.assistantId), isFalse);
      },
    );
  });

  group('restart recovery', () {
    test('maps pending states after restart without re-POSTing', () async {
      final h = await _createHarness();
      addTearDown(h.dispose);
      final nowMs = h.clock.now.millisecondsSinceEpoch;

      // Already local-queued / submitting without a taskId must not auto-submit.
      final conv1 = await h.chatService.createConversation(title: '1');
      final local = await _createTurn(h, conversationId: conv1.id);
      await _insertPendingPart(
        h,
        assistantId: local.assistantId,
        userMessageId: local.userId,
        state: VideoJobState.localQueued,
      );
      final conv2 = await h.chatService.createConversation(title: '2');
      final submitting = await _createTurn(h, conversationId: conv2.id);
      await _insertPendingPart(
        h,
        assistantId: submitting.assistantId,
        userMessageId: submitting.userId,
        state: VideoJobState.submitting,
      );

      // Downloading without taskId: existing file succeeds, missing file fails.
      final conv3 = await h.chatService.createConversation(title: '3');
      final downloadingOk = await _createTurn(h, conversationId: conv3.id);
      final existingPath = p.join(h.videoDir.path, 'vid_existing.mp4');
      await File(existingPath).writeAsBytes(_mp4(), flush: true);
      await _insertPendingPart(
        h,
        assistantId: downloadingOk.assistantId,
        userMessageId: downloadingOk.userId,
        state: VideoJobState.downloading,
        resultPath: existingPath,
      );
      final conv4 = await h.chatService.createConversation(title: '4');
      final downloadingMissing = await _createTurn(h, conversationId: conv4.id);
      await _insertPendingPart(
        h,
        assistantId: downloadingMissing.assistantId,
        userMessageId: downloadingMissing.userId,
        state: VideoJobState.downloading,
        resultPath: p.join(h.videoDir.path, 'gone.mp4'),
      );

      // Remote states with a taskId resume polling.
      final conv5 = await h.chatService.createConversation(title: '5');
      final remote = await _createTurn(h, conversationId: conv5.id);
      await _insertPendingPart(
        h,
        assistantId: remote.assistantId,
        userMessageId: remote.userId,
        state: VideoJobState.running,
        taskId: 'task-resume',
        submittedAtMs: nowMs,
      );
      final conv6 = await h.chatService.createConversation(title: '6');
      final submittingWithId = await _createTurn(h, conversationId: conv6.id);
      await _insertPendingPart(
        h,
        assistantId: submittingWithId.assistantId,
        userMessageId: submittingWithId.userId,
        state: VideoJobState.submitting,
        taskId: 'task-submit',
        submittedAtMs: nowMs,
      );

      await h.manager.start();
      await _waitUntil(
        () async =>
            (await _partOf(h, local.assistantId))!.jobState ==
                VideoJobState.interrupted &&
            (await _partOf(h, submitting.assistantId))!.jobState ==
                VideoJobState.interrupted &&
            (await _partOf(h, downloadingOk.assistantId))!.jobState ==
                VideoJobState.succeeded &&
            (await _partOf(h, downloadingMissing.assistantId))!.jobState ==
                VideoJobState.failed &&
            (await _partOf(h, remote.assistantId))!.jobState ==
                VideoJobState.succeeded &&
            (await _partOf(h, submittingWithId.assistantId))!.jobState ==
                VideoJobState.succeeded,
        timeout: const Duration(seconds: 12),
        reason: 'all resumed states resolved',
      );

      expect(
        (await _partOf(h, local.assistantId))!.error?.code,
        'restored_interrupted',
      );
      expect(
        (await _partOf(h, submitting.assistantId))!.error?.code,
        'restored_interrupted',
      );
      expect(
        (await _partOf(h, downloadingMissing.assistantId))!.error?.code,
        'video_generation_failed',
      );
      expect((await _partOf(h, remote.assistantId))!.taskId, 'task-resume');
      // No new remote tasks were created by resume.
      expect(h.adapter.createCalls, 0);
      expect(h.fetcher.videoCalls, 2);
    });

    test(
      '50 pending localQueued jobs resolve quickly on startup scan',
      () async {
        final h = await _createHarness();
        addTearDown(h.dispose);
        final turns =
            <({String conversationId, String userId, String assistantId})>[];
        for (var i = 0; i < 50; i++) {
          final conv = await h.chatService.createConversation(title: 'c$i');
          final turn = await _createTurn(h, conversationId: conv.id);
          await _insertPendingPart(
            h,
            assistantId: turn.assistantId,
            userMessageId: turn.userId,
            state: VideoJobState.localQueued,
          );
          turns.add(turn);
        }
        await h.manager.start();
        await _waitUntil(
          () async {
            for (final turn in turns) {
              final part = await _partOf(h, turn.assistantId);
              if (part?.jobState != VideoJobState.interrupted) return false;
            }
            return true;
          },
          timeout: const Duration(seconds: 20),
          reason: '50 pending jobs resolved',
        );
        expect(h.adapter.createCalls, 0);
      },
    );
  });

  group('lifecycle', () {
    test('pause stops polling and resume queries immediately', () async {
      final h = await _createHarness();
      addTearDown(h.dispose);
      var hold = true;
      h.adapter.onQuery = (handle, token) async {
        if (hold) {
          return const VideoTaskSnapshot(
            status: VideoRemoteStatus.running,
            rawStatus: 'running',
          );
        }
        return const VideoTaskSnapshot(
          status: VideoRemoteStatus.succeeded,
          rawStatus: 'succeeded',
          videoUrl: 'https://ark.example.com/v.mp4',
        );
      };
      final turn = await _createTurn(h);
      await _submit(h, turn);
      await _waitUntil(
        () async =>
            (await _partOf(h, turn.assistantId))?.jobState ==
            VideoJobState.running,
        reason: 'running',
      );
      h.manager.pause();
      await Future<void>.delayed(const Duration(milliseconds: 15));
      final pausedCalls = h.adapter.queryCalls;
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(h.adapter.queryCalls, pausedCalls);
      hold = false;
      h.manager.resume();
      await _waitUntil(
        () async =>
            (await _partOf(h, turn.assistantId))?.jobState ==
            VideoJobState.succeeded,
        reason: 'resumed success',
      );
      expect(h.adapter.queryCalls, pausedCalls + 1);
    });
  });
}
