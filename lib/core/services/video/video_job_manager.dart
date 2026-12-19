// Application-level video generation job manager.
//
// Responsibilities: submit queue (1 active turn per conversation, 2 remote jobs
// globally), Ark create/query polling with backoff and Retry-After, write-ahead
// taskId persistence, download + poster orchestration, startup resume, cancel
// and lifecycle pause/resume. It never depends on chat widgets, and
// `ChatService` never imports this file.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../providers/settings_provider.dart';
import '../api/stream_cancellation.dart';
import '../chat/chat_service.dart';
import '../chat/storage/message_part_codec.dart';
import '../chat/storage/video_part_row.dart';
import '../file/generated_video_store.dart';
import '../logging/flutter_logger.dart';
import 'ark_video_adapter.dart';
import 'seedance_models.dart';
import 'video_model_capabilities.dart';
import 'video_model_registry.dart';
import 'video_result_fetcher.dart';

typedef VideoProviderConfigLookup = ProviderConfig Function(String providerKey);

class _VideoJob {
  _VideoJob({
    required this.conversationId,
    required this.assistantMessageId,
    required this.userMessageId,
    required this.prompt,
    required this.options,
    required this.inputs,
    required this.meta,
  });

  final String conversationId;
  final String assistantMessageId;
  final String userMessageId;
  final String prompt;
  final VideoGenerationOptions options;
  final List<VideoGenerationInput> inputs;
  VideoGenerationJobMetadata meta;
  VideoGenerationResult? result;

  CancelToken? cancelToken;
  CancelToken? downloadToken;
  Timer? timer;
  bool started = false;
  bool finished = false;
  bool cancelRequested = false;
  bool queryInFlight = false;
  bool downloadInFlight = false;
  Duration? pollDelay;
  int pollFailures = 0;
  int unknownCount = 0;
  int? lastProgressPersistMs;
}

class VideoJobManager extends ChangeNotifier {
  VideoJobManager({
    required ChatService chatService,
    required VideoProviderConfigLookup providerConfigLookup,
    VideoGenerationAdapter? adapter,
    VideoResultFetcher? resultFetcher,
    GeneratedVideoStore? store,
    DateTime Function()? clock,
    this.maxGlobalActive = 2,
    this.perConversationActive = 1,
    Duration? initialPollDelay,
    Duration? maxPollDelay,
    Duration? pollIncrement,
    Duration? slowPollInterval,
    List<Duration>? pollFailureBackoff,
  }) : initialPollDelay = initialPollDelay ?? defaultInitialPollDelay,
       maxPollDelay = maxPollDelay ?? defaultMaxPollDelay,
       pollIncrement = pollIncrement ?? defaultPollIncrement,
       slowPollInterval = slowPollInterval ?? defaultSlowPollInterval,
       pollFailureBackoff = List<Duration>.unmodifiable(
         pollFailureBackoff ?? defaultPollFailureBackoff,
       ),
       _chatService = chatService,
       _configLookup = providerConfigLookup,
       _store = store ?? GeneratedVideoStore(),
       _fetcher = resultFetcher ?? VideoResultFetcher(),
       _clock = clock ?? DateTime.now,
       _clientsByToken = <CancelToken, Set<http.Client>>{} {
    final defaultAdapter = ArkVideoAdapter(
      configLookup: providerConfigLookup,
      activeClientsByToken: _clientsByToken,
    );
    _adapter = adapter ?? defaultAdapter;
    active = this;
  }

  static const Duration activePollLimit = Duration(minutes: 30);
  static const Duration taskLifetimeLimit = Duration(hours: 24);
  static const Duration defaultInitialPollDelay = Duration(seconds: 3);
  static const Duration defaultMaxPollDelay = Duration(seconds: 8);
  static const Duration defaultPollIncrement = Duration(seconds: 1);
  static const Duration defaultSlowPollInterval = Duration(seconds: 60);
  static const List<Duration> defaultPollFailureBackoff = <Duration>[
    Duration(seconds: 1),
    Duration(seconds: 2),
    Duration(seconds: 4),
  ];
  static const int _maxPollFailures = 3;
  static const int _maxUnknown = 5;

  /// Last created manager; used by backup/restore paths to cancel jobs before
  /// clearing or restoring storage without depending on widget state.
  static VideoJobManager? active;

  final ChatService _chatService;
  final VideoProviderConfigLookup _configLookup;
  final GeneratedVideoStore _store;
  final VideoResultFetcher _fetcher;
  final DateTime Function() _clock;
  final Map<CancelToken, Set<http.Client>> _clientsByToken;
  late final VideoGenerationAdapter _adapter;

  final int maxGlobalActive;
  final int perConversationActive;
  final Duration initialPollDelay;
  final Duration maxPollDelay;
  final Duration pollIncrement;
  final Duration slowPollInterval;
  final List<Duration> pollFailureBackoff;

  final Map<String, _VideoJob> _jobs = <String, _VideoJob>{};
  final Set<String> _completedUnseenConversations = <String>{};
  bool _paused = false;
  bool _disposed = false;

  // ---------------------------------------------------------------------------
  // Public queries
  // ---------------------------------------------------------------------------

  Set<String> get activeConversationIds => <String>{
    for (final job in _jobs.values)
      if (!job.finished) job.conversationId,
  };

  bool hasActiveVideoForConversation(String conversationId) => _jobs.values.any(
    (job) => !job.finished && job.conversationId == conversationId,
  );

  bool hasActiveVideoForMessage(String messageId) {
    final job = _jobs[messageId];
    return job != null && !job.finished;
  }

  bool hasCompletedUnseenVideo(String conversationId) =>
      _completedUnseenConversations.contains(conversationId);

  void markConversationVideoSeen(String conversationId) {
    if (_completedUnseenConversations.remove(conversationId)) {
      _notify();
    }
  }

  // ---------------------------------------------------------------------------
  // Submit
  // ---------------------------------------------------------------------------

  /// Creates the `video_generation` part (`pending` / `local_queued`) and
  /// enqueues the job. This is the only place that inserts video parts.
  /// Throws [VideoTaskException] before the part is created when the request
  /// or model is not valid.
  Future<String> submitTurn({
    required String conversationId,
    required String userMessageId,
    required String assistantMessageId,
    required String providerKey,
    required String modelId,
    required String prompt,
    required VideoGenerationOptions options,
    List<VideoGenerationInput> inputs = const <VideoGenerationInput>[],
  }) async {
    final cfg = _lookupConfig(providerKey);
    if (cfg == null) {
      throw const VideoTaskException(
        'model_unavailable',
        'The selected video provider is no longer available.',
      );
    }
    final caps = VideoModelRegistry.capabilitiesFor(cfg, modelId);
    if (caps == null) {
      throw const VideoTaskException(
        'model_unavailable',
        'The selected model is not an available video-output model.',
      );
    }
    final now = _nowMs();
    final job = _VideoJob(
      conversationId: conversationId,
      assistantMessageId: assistantMessageId,
      userMessageId: userMessageId,
      prompt: prompt,
      options: options.copyWith(modelName: modelId),
      inputs: List<VideoGenerationInput>.unmodifiable(inputs),
      meta: VideoGenerationJobMetadata(
        jobId: 'job_${now}_${assistantMessageId.hashCode.toRadixString(16)}',
        jobState: VideoJobState.localQueued,
        providerKey: providerKey,
        modelId: modelId,
        userMessageId: userMessageId,
        assistantMessageId: assistantMessageId,
        createdAtMs: now,
        updatedAtMs: now,
        modelName: modelId,
      ),
    );
    await _validateJobRequest(job, caps, checkFiles: true);

    await _persist(job, throwOnError: true);
    _jobs[assistantMessageId] = job;
    try {
      await _chatService.updateMessage(assistantMessageId, isStreaming: false);
    } catch (_) {}
    _notify();
    _schedule();
    return job.meta.jobId;
  }

  Future<void> _validateJobRequest(
    _VideoJob job,
    VideoModelCapabilities caps, {
    bool checkFiles = false,
  }) async {
    final prompt = job.prompt;
    if (prompt.trim().isEmpty) {
      throw const VideoTaskException(
        'video_invalid_request',
        'The video prompt must not be empty.',
      );
    }
    if (prompt.length > caps.maxPromptChars) {
      throw VideoTaskException(
        'option_not_supported',
        'The prompt exceeds ${caps.maxPromptChars} characters.',
      );
    }
    final options = job.options;
    if (job.inputs.isNotEmpty && !caps.supportsAnyImage) {
      throw const VideoTaskException(
        'option_not_supported',
        'This text-to-video model does not accept images.',
      );
    }
    if (options.aspectRatio != null &&
        options.aspectRatio!.isNotEmpty &&
        options.aspectRatio != 'auto' &&
        options.aspectRatio != 'adaptive' &&
        !caps.isValidRatio(options.aspectRatio)) {
      throw VideoTaskException(
        'option_not_supported',
        'Aspect ratio ${options.aspectRatio} is not supported.',
      );
    }
    if (options.durationSec != null &&
        !caps.isValidDuration(options.durationSec)) {
      throw VideoTaskException(
        'option_not_supported',
        'Duration ${options.durationSec}s is not supported.',
      );
    }
    if (options.resolution != null &&
        options.resolution!.trim().isNotEmpty &&
        !caps.isValidResolution(options.resolution)) {
      throw VideoTaskException(
        'option_not_supported',
        'Resolution ${options.resolution} is not supported.',
      );
    }
    final counts = <VideoSourceRole, int>{
      for (final role in VideoSourceRole.values) role: 0,
    };
    for (final input in job.inputs) {
      counts[input.role] = (counts[input.role] ?? 0) + 1;
    }
    final firstFrames = counts[VideoSourceRole.firstFrame] ?? 0;
    final lastFrames = counts[VideoSourceRole.lastFrame] ?? 0;
    final references = counts[VideoSourceRole.referenceImage] ?? 0;
    if (firstFrames > 1 || lastFrames > 1) {
      throw const VideoTaskException(
        'option_not_supported',
        'Only one first frame and one last frame are allowed.',
      );
    }
    if (firstFrames > 0 && !caps.supportsFirstFrame) {
      throw const VideoTaskException(
        'option_not_supported',
        'This model does not accept a first frame.',
      );
    }
    if (lastFrames > 0 && !caps.supportsLastFrame) {
      throw const VideoTaskException(
        'option_not_supported',
        'This model does not accept a last frame.',
      );
    }
    if (references > 0 &&
        (caps.maxReferenceImages == 0 ||
            references > caps.maxReferenceImages)) {
      throw VideoTaskException(
        'option_not_supported',
        'This model accepts at most ${caps.maxReferenceImages} reference images.',
      );
    }
    if (caps.framesExcludeReferences &&
        (firstFrames > 0 || lastFrames > 0) &&
        references > 0) {
      throw const VideoTaskException(
        'option_not_supported',
        'First/last frames cannot be mixed with reference images.',
      );
    }
    if (caps.requiresFirstFrame && firstFrames == 0) {
      throw const VideoTaskException(
        'video_first_frame_required',
        'This model requires a first frame image.',
      );
    }
    if (checkFiles) {
      for (final input in job.inputs) {
        final path = input.path.trim();
        if (path.isEmpty) {
          throw const VideoTaskException(
            'video_invalid_request',
            'A source image path is empty.',
          );
        }
        try {
          if (!await File(path).exists()) {
            throw const VideoTaskException(
              'video_invalid_request',
              'A source image file no longer exists.',
            );
          }
        } catch (e) {
          if (e is VideoTaskException) rethrow;
          throw const VideoTaskException(
            'video_invalid_request',
            'A source image file is not readable.',
          );
        }
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Startup resume
  // ---------------------------------------------------------------------------

  /// Scans pending `video_generation` parts after startup. Never auto-submits
  /// a `local_queued` job; jobs with a saved taskId continue querying.
  Future<void> start() => resumePending();

  Future<void> resumePending() async {
    List<StoredVideoPart> pending;
    try {
      pending = await _chatService.listPendingVideoGenerationParts();
    } catch (error) {
      FlutterLogger.log('video resume scan failed: $error', tag: 'video');
      return;
    }
    for (final stored in pending) {
      try {
        await _resumeStoredPart(stored);
      } catch (error) {
        FlutterLogger.log(
          'video resume part failed (${stored.messageId}): $error',
          tag: 'video',
        );
      }
    }
    _notify();
    if (!_paused) _resumeActiveQueries();
    _schedule();
  }

  Future<void> _resumeStoredPart(StoredVideoPart stored) async {
    if (_jobs.containsKey(stored.messageId)) return;
    final metaMap = decodeJsonMap(stored.metadataJson);
    final meta = VideoGenerationJobMetadata.fromJson(
      metaMap,
      fallbackMessageId: stored.messageId,
      fallbackJobId: 'job_${stored.messageId}',
    );
    final argsMap = decodeJsonMap(stored.argumentsJson);
    final inputs = <VideoGenerationInput>[];
    final rawInputs = argsMap['inputs'];
    if (rawInputs is List) {
      for (final raw in rawInputs) {
        final input = VideoGenerationInput.tryFromJson(raw);
        if (input != null) inputs.add(input);
      }
    }
    final prompt = (argsMap['prompt'] ?? '').toString();
    final options = VideoGenerationOptions.fromJson(argsMap['options']);
    var userId = meta.userMessageId;
    if (userId.isEmpty) {
      try {
        final parts = await _chatService.videoPartsForMessages(<String>[
          stored.messageId,
        ]);
        if (parts.isNotEmpty) userId = parts.first.userMessageId;
      } catch (_) {}
    }
    final job = _VideoJob(
      conversationId: stored.conversationId,
      assistantMessageId: stored.messageId,
      userMessageId: userId,
      prompt: prompt,
      options: options,
      inputs: List<VideoGenerationInput>.unmodifiable(inputs),
      meta: meta.copyWith(modelName: meta.modelName ?? options.modelName),
    );
    final state = meta.jobState;
    if (state == VideoJobState.succeeded) {
      await _finishJob(
        job,
        state: VideoJobState.interrupted,
        error: const VideoGenerationError(
          code: 'restored_interrupted',
          retryable: false,
        ),
      );
      return;
    }
    if (state == VideoJobState.failed ||
        state == VideoJobState.cancelled ||
        state == VideoJobState.interrupted) {
      await _finishJob(
        job,
        state: VideoJobState.interrupted,
        error: const VideoGenerationError(
          code: 'restored_interrupted',
          retryable: false,
        ),
      );
      return;
    }
    if (state == VideoJobState.localQueued ||
        (state == VideoJobState.submitting &&
            (meta.taskId == null || meta.taskId!.isEmpty))) {
      await _finishJob(
        job,
        state: VideoJobState.interrupted,
        error: const VideoGenerationError(
          code: 'restored_interrupted',
          retryable: false,
        ),
      );
      return;
    }
    final taskId = meta.taskId;
    if (state == VideoJobState.downloading &&
        (taskId == null || taskId.isEmpty)) {
      if (await GeneratedVideoStore.completedFileExists(meta.resultPath)) {
        job.result = VideoGenerationResult(
          path: meta.resultPath!,
          posterPath: meta.posterPath,
          durationSec: options.durationSec,
          resolution: options.resolution,
          ratio: options.aspectRatio,
        );
        await _finishJob(job, state: VideoJobState.succeeded, clearError: true);
      } else {
        await _finishJob(
          job,
          state: VideoJobState.failed,
          error: const VideoGenerationError(
            code: 'video_generation_failed',
            retryable: false,
          ),
        );
      }
      return;
    }
    if (taskId == null || taskId.isEmpty) {
      await _finishJob(
        job,
        state: VideoJobState.interrupted,
        error: const VideoGenerationError(
          code: 'restored_interrupted',
          retryable: false,
        ),
      );
      return;
    }
    final normalized = state == VideoJobState.submitting
        ? VideoJobState.remoteQueued
        : state;
    job.meta = job.meta.copyWith(
      jobState: normalized,
      updatedAtMs: _nowMs(),
      clearError: true,
    );
    job.started = true;
    job.cancelToken = CancelToken();
    _jobs[job.assistantMessageId] = job;
    await _persist(job);
    if (!_paused) unawaited(_pollJob(job));
  }

  // ---------------------------------------------------------------------------
  // Queue + scheduling
  // ---------------------------------------------------------------------------

  void _schedule() {
    if (_paused || _disposed) return;
    while (true) {
      final started = _jobs.values
          .where((job) => job.started && !job.finished)
          .toList(growable: false);
      if (started.length >= maxGlobalActive) break;
      final busyConversations = <String, int>{};
      for (final job in started) {
        busyConversations[job.conversationId] =
            (busyConversations[job.conversationId] ?? 0) + 1;
      }
      _VideoJob? next;
      for (final job in _jobs.values) {
        if (job.finished || job.started || job.cancelRequested) continue;
        if (job.meta.jobState != VideoJobState.localQueued) continue;
        if ((busyConversations[job.conversationId] ?? 0) >=
            perConversationActive) {
          continue;
        }
        if (next == null ||
            job.meta.createdAtMs < next.meta.createdAtMs ||
            (job.meta.createdAtMs == next.meta.createdAtMs &&
                job.assistantMessageId.compareTo(next.assistantMessageId) <
                    0)) {
          next = job;
        }
      }
      if (next == null) break;
      next.started = true;
      unawaited(_startJob(next));
    }
  }

  Future<void> _startJob(_VideoJob job) async {
    if (job.finished || job.cancelRequested) return;
    job.cancelToken = CancelToken();
    job.meta = job.meta.copyWith(
      jobState: VideoJobState.submitting,
      updatedAtMs: _nowMs(),
      clearError: true,
    );
    await _persist(job);
    if (job.finished || job.cancelRequested) return;

    final cfg = _lookupConfig(job.meta.providerKey);
    if (cfg == null) {
      await _finishJob(
        job,
        state: VideoJobState.failed,
        error: const VideoGenerationError(
          code: 'model_unavailable',
          retryable: false,
        ),
      );
      return;
    }
    final caps = _capsForJob(cfg, job.meta.modelId);
    if (caps == null) {
      await _finishJob(
        job,
        state: VideoJobState.failed,
        error: const VideoGenerationError(
          code: 'model_unavailable',
          retryable: false,
        ),
      );
      return;
    }
    try {
      await _validateJobRequest(job, caps, checkFiles: true);
      final token = job.cancelToken!;
      final handle = await _adapter.createTask(
        VideoTaskRequest(
          providerKey: job.meta.providerKey,
          modelId: job.meta.modelId,
          prompt: job.prompt,
          options: job.options,
          inputs: job.inputs,
          capabilities: caps,
        ),
        cancelToken: token,
      );
      if (job.finished) {
        // Cancelled while the POST was in flight; best-effort remote cancel.
        unawaited(_safeCancelRemote(job, handle));
        return;
      }
      if (job.cancelRequested) {
        unawaited(_safeCancelRemote(job, handle));
        return;
      }
      job.meta = job.meta.copyWith(
        jobState: VideoJobState.remoteQueued,
        taskId: handle.taskId,
        submittedAtMs: _nowMs(),
        updatedAtMs: _nowMs(),
        remoteStatus: 'queued',
        clearError: true,
      );
      await _persist(job);
      if (job.finished || job.cancelRequested) return;
      job.pollDelay = null;
      _scheduleNextPoll(job);
    } on VideoTaskException catch (e) {
      if (job.finished) return;
      if (job.cancelRequested || e.code == 'video_cancelled') {
        await _finishJob(
          job,
          state: VideoJobState.cancelled,
          error: const VideoGenerationError(code: 'video_cancelled'),
        );
        return;
      }
      final uncertain =
          e.code == 'video_network_error' ||
          (e.code == 'video_timeout' && e.httpStatus == null);
      await _finishJob(
        job,
        state: uncertain ? VideoJobState.interrupted : VideoJobState.failed,
        error: VideoGenerationError(
          code: e.code,
          message: e.message,
          retryable: e.retryable,
        ),
      );
    } catch (e) {
      if (job.finished) return;
      if (job.cancelRequested) {
        await _finishJob(
          job,
          state: VideoJobState.cancelled,
          error: const VideoGenerationError(code: 'video_cancelled'),
        );
        return;
      }
      await _finishJob(
        job,
        state: VideoJobState.interrupted,
        error: VideoGenerationError(
          code: 'video_network_error',
          message: e.toString(),
          retryable: true,
        ),
      );
    }
  }

  Future<void> _safeCancelRemote(_VideoJob job, VideoTaskHandle handle) async {
    try {
      await _adapter.cancelTask(handle);
    } catch (_) {}
  }

  // ---------------------------------------------------------------------------
  // Polling
  // ---------------------------------------------------------------------------

  void _scheduleNextPoll(_VideoJob job, {Duration? overrideDelay}) {
    if (job.finished || job.cancelRequested || _paused || _disposed) return;
    job.timer?.cancel();
    job.timer = null;
    final submitted = job.meta.submittedAtMs ?? job.meta.createdAtMs;
    final elapsedMs = _nowMs() - submitted;
    final Duration delay;
    if (overrideDelay != null) {
      delay = overrideDelay;
    } else if (elapsedMs > activePollLimit.inMilliseconds) {
      delay = slowPollInterval;
    } else if (job.pollDelay == null) {
      delay = initialPollDelay;
    } else {
      final next = job.pollDelay! + pollIncrement;
      delay = next > maxPollDelay ? maxPollDelay : next;
    }
    job.pollDelay = delay;
    job.timer = Timer(delay, () {
      job.timer = null;
      unawaited(_pollJob(job));
    });
  }

  Future<void> _pollJob(_VideoJob job) async {
    if (job.finished || job.cancelRequested || _paused || _disposed) return;
    if (job.queryInFlight) return;
    final taskId = job.meta.taskId;
    if (taskId == null || taskId.isEmpty) return;
    final submitted = job.meta.submittedAtMs ?? job.meta.createdAtMs;
    if (submitted > 0 &&
        _nowMs() - submitted > taskLifetimeLimit.inMilliseconds) {
      await _finishJob(
        job,
        state: VideoJobState.failed,
        error: const VideoGenerationError(
          code: 'task_expired',
          retryable: false,
        ),
      );
      return;
    }
    final cfg = _lookupConfig(job.meta.providerKey);
    if (cfg == null) {
      await _finishJob(
        job,
        state: VideoJobState.failed,
        error: const VideoGenerationError(
          code: 'model_unavailable',
          retryable: false,
        ),
      );
      return;
    }
    final token = job.cancelToken ??= CancelToken();
    job.queryInFlight = true;
    try {
      final snapshot = await _adapter.queryTask(
        VideoTaskHandle(
          providerKey: job.meta.providerKey,
          modelId: job.meta.modelId,
          taskId: taskId,
          baseUrl: cfg.baseUrl,
        ),
        cancelToken: token,
      );
      if (job.finished || job.cancelRequested) return;
      job.pollFailures = 0;
      await _applySnapshot(job, snapshot);
    } on VideoTaskException catch (e) {
      if (job.finished || job.cancelRequested) return;
      if (token.isCancelled || e.code == 'video_cancelled') return;
      await _handlePollFailure(job, e);
    } catch (e) {
      if (job.finished || job.cancelRequested) return;
      if (token.isCancelled) return;
      await _handlePollFailure(
        job,
        VideoTaskException('video_timeout', e.toString()),
      );
    } finally {
      job.queryInFlight = false;
    }
  }

  Future<void> _handlePollFailure(_VideoJob job, VideoTaskException e) async {
    final transient =
        e.code == 'video_timeout' ||
        e.code == 'video_network_error' ||
        e.code == 'video_rate_limit' ||
        e.retryable;
    if (!transient) {
      await _finishJob(
        job,
        state: VideoJobState.failed,
        error: VideoGenerationError(
          code: e.code,
          message: e.message,
          retryable: false,
        ),
      );
      return;
    }
    job.pollFailures += 1;
    if (job.pollFailures > _maxPollFailures) {
      await _finishJob(
        job,
        state: VideoJobState.interrupted,
        error: VideoGenerationError(
          code: e.code,
          message: e.message,
          retryable: true,
        ),
      );
      return;
    }
    var delay = Duration.zero;
    if (pollFailureBackoff.isNotEmpty) {
      final backoffIndex = job.pollFailures - 1 < pollFailureBackoff.length
          ? job.pollFailures - 1
          : pollFailureBackoff.length - 1;
      delay = pollFailureBackoff[backoffIndex];
    }
    final retryAfter = e.retryAfterSeconds;
    if (retryAfter != null && retryAfter > 0) {
      final retryDelay = Duration(seconds: retryAfter);
      if (retryDelay > delay) delay = retryDelay;
    }
    _scheduleNextPoll(job, overrideDelay: delay);
  }

  Future<void> _applySnapshot(_VideoJob job, VideoTaskSnapshot snapshot) async {
    if (job.finished || job.cancelRequested) return;
    if (snapshot.progress != null) {
      await _maybePersistProgress(job, snapshot.progress!);
    }
    if (job.finished || job.cancelRequested) return;
    switch (snapshot.status) {
      case VideoRemoteStatus.queued:
      case VideoRemoteStatus.running:
        job.unknownCount = 0;
        final desired = snapshot.status == VideoRemoteStatus.queued
            ? VideoJobState.remoteQueued
            : VideoJobState.running;
        final stateChanged = job.meta.jobState != desired;
        final remote = snapshot.rawStatus;
        final remoteChanged = job.meta.remoteStatus != remote;
        if (stateChanged || remoteChanged) {
          job.meta = job.meta.copyWith(
            jobState: desired,
            remoteStatus: remote,
            updatedAtMs: _nowMs(),
            clearError: true,
          );
        }
        if (stateChanged) {
          await _persist(job);
        }
        if (job.finished || job.cancelRequested) return;
        _scheduleNextPoll(job);
        return;
      case VideoRemoteStatus.succeeded:
        job.unknownCount = 0;
        job.meta = job.meta.copyWith(
          jobState: VideoJobState.downloading,
          remoteStatus: snapshot.rawStatus,
          updatedAtMs: _nowMs(),
        );
        await _persist(job);
        if (job.finished || job.cancelRequested) return;
        await _downloadJob(job, snapshot);
        return;
      case VideoRemoteStatus.failed:
      case VideoRemoteStatus.expired:
      case VideoRemoteStatus.cancelled:
        job.unknownCount = 0;
        final code = snapshot.status == VideoRemoteStatus.expired
            ? 'task_expired'
            : snapshot.status == VideoRemoteStatus.cancelled
            ? 'video_cancelled'
            : (snapshot.errorCode ?? 'video_task_failed');
        await _finishJob(
          job,
          state: VideoJobState.failed,
          error: VideoGenerationError(
            code: code,
            message: snapshot.errorMessage ?? '',
            retryable: snapshot.errorRetryable,
          ),
        );
        return;
      case VideoRemoteStatus.unknown:
        job.unknownCount += 1;
        if (job.unknownCount >= _maxUnknown) {
          await _finishJob(
            job,
            state: VideoJobState.failed,
            error: VideoGenerationError(
              code: snapshot.errorCode ?? 'video_generation_failed',
              message: snapshot.errorMessage ?? '',
              retryable: false,
            ),
          );
          return;
        }
        _scheduleNextPoll(job);
        return;
    }
  }

  Future<void> _maybePersistProgress(_VideoJob job, int progress) async {
    final clamped = progress < 0 ? 0 : (progress > 100 ? 100 : progress);
    final last = job.meta.progress;
    if (last == clamped) return;
    final now = _nowMs();
    final lastAt = job.lastProgressPersistMs;
    final shouldPersist =
        last == null ||
        (clamped - last).abs() >= 5 ||
        lastAt == null ||
        now - lastAt >= 10000;
    if (!shouldPersist) return;
    job.meta = job.meta.copyWith(progress: clamped, updatedAtMs: now);
    job.lastProgressPersistMs = now;
    await _persist(job);
  }

  // ---------------------------------------------------------------------------
  // Download
  // ---------------------------------------------------------------------------

  Future<void> _downloadJob(_VideoJob job, VideoTaskSnapshot snapshot) async {
    if (job.finished || job.cancelRequested) return;
    final url = snapshot.videoUrl;
    if (url == null || url.trim().isEmpty) {
      await _finishJob(
        job,
        state: VideoJobState.failed,
        error: const VideoGenerationError(
          code: 'video_generation_failed',
          retryable: false,
        ),
      );
      return;
    }
    final cfg = _lookupConfig(job.meta.providerKey);
    if (cfg == null) {
      await _finishJob(
        job,
        state: VideoJobState.failed,
        error: const VideoGenerationError(
          code: 'model_unavailable',
          retryable: false,
        ),
      );
      return;
    }
    job.downloadInFlight = true;
    final token = job.downloadToken = CancelToken();
    String? targetPath;
    try {
      targetPath = await _store.allocateVideoPath();
      final downloaded = await _fetcher.downloadVideo(
        url: url,
        cfg: cfg,
        targetPath: targetPath,
        cancelToken: token,
      );
      if (job.finished || job.cancelRequested) {
        await GeneratedVideoStore.deleteFiles(<String>[targetPath]);
        return;
      }
      String? posterPath;
      final posterUrl = snapshot.posterUrl;
      if (posterUrl != null && posterUrl.trim().isNotEmpty) {
        final tempPoster = '$targetPath.poster.dl';
        try {
          await _fetcher.downloadPoster(
            url: posterUrl,
            cfg: cfg,
            targetPath: tempPoster,
            cancelToken: token,
          );
          final file = File(tempPoster);
          if (await file.exists()) {
            final bytes = await file.readAsBytes();
            posterPath = await GeneratedVideoStore.savePosterBytes(
              targetPath,
              bytes,
            );
          }
        } catch (_) {
          posterPath = null;
        } finally {
          try {
            final file = File(tempPoster);
            if (await file.exists()) await file.delete();
          } catch (_) {}
        }
      }
      if (posterPath == null) {
        String? firstFramePath;
        for (final input in job.inputs) {
          if (input.role == VideoSourceRole.firstFrame) {
            firstFramePath = input.path;
            break;
          }
        }
        posterPath = await GeneratedVideoStore.saveFirstFramePoster(
          targetPath,
          firstFramePath,
        );
      }
      if (job.finished || job.cancelRequested) {
        await GeneratedVideoStore.deleteFiles(<String?>[
          targetPath,
          posterPath,
        ]);
        return;
      }
      job.result = buildVideoResult(
        path: targetPath,
        bytes: downloaded.bytes,
        sha256: downloaded.sha256,
        posterPath: posterPath,
        durationSec: snapshot.durationSec ?? '${job.options.durationSec ?? ''}',
        resolution: snapshot.resolution ?? job.options.resolution,
        ratio: snapshot.ratio ?? job.options.aspectRatio,
      );
      job.meta = job.meta.copyWith(
        jobState: VideoJobState.succeeded,
        updatedAtMs: _nowMs(),
        progress: 100,
        resultPath: targetPath,
        posterPath: posterPath,
        remoteStatus: snapshot.rawStatus,
        clearError: true,
      );
      await _finishJob(job, state: VideoJobState.succeeded, clearError: true);
    } on StreamCancelledException {
      if (targetPath != null) {
        await GeneratedVideoStore.deleteFiles(<String>[targetPath]);
      }
      if (!job.finished) {
        await _finishJob(
          job,
          state: VideoJobState.cancelled,
          error: const VideoGenerationError(code: 'video_cancelled'),
        );
      }
    } on VideoTaskException catch (e) {
      if (job.finished) {
        if (targetPath != null) {
          await GeneratedVideoStore.deleteFiles(<String>[targetPath]);
        }
        return;
      }
      if (job.cancelRequested || e.code == 'video_cancelled') {
        await _finishJob(
          job,
          state: VideoJobState.cancelled,
          error: const VideoGenerationError(code: 'video_cancelled'),
        );
        return;
      }
      if (targetPath != null) {
        await GeneratedVideoStore.deleteFiles(<String>[targetPath]);
      }
      await _finishJob(
        job,
        state: VideoJobState.failed,
        error: VideoGenerationError(
          code: e.code,
          message: e.message,
          retryable: e.retryable,
        ),
      );
    } catch (e) {
      if (job.finished) {
        if (targetPath != null) {
          await GeneratedVideoStore.deleteFiles(<String>[targetPath]);
        }
        return;
      }
      if (targetPath != null) {
        await GeneratedVideoStore.deleteFiles(<String>[targetPath]);
      }
      if (job.cancelRequested) {
        await _finishJob(
          job,
          state: VideoJobState.cancelled,
          error: const VideoGenerationError(code: 'video_cancelled'),
        );
        return;
      }
      await _finishJob(
        job,
        state: VideoJobState.failed,
        error: VideoGenerationError(
          code: 'video_generation_failed',
          message: e.toString(),
          retryable: false,
        ),
      );
    } finally {
      job.downloadInFlight = false;
      job.downloadToken = null;
      _schedule();
    }
  }

  /// Re-queries the saved taskId and downloads again without creating a new
  /// paid remote task. Returns false when the part has no taskId or is active.
  Future<bool> retryDownload(String assistantMessageId) async {
    if (_jobs.containsKey(assistantMessageId)) return false;
    List<VideoGenerationUIPart> parts;
    try {
      parts = await _chatService.videoPartsForMessages(<String>[
        assistantMessageId,
      ]);
    } catch (_) {
      return false;
    }
    if (parts.isEmpty) return false;
    final part = parts.first;
    final taskId = part.taskId;
    if (taskId == null || taskId.isEmpty) return false;
    final conversationId =
        _chatService.getConversationIdForMessage(assistantMessageId) ?? '';
    final now = _nowMs();
    final job = _VideoJob(
      conversationId: conversationId,
      assistantMessageId: assistantMessageId,
      userMessageId: part.userMessageId,
      prompt: part.prompt,
      options: part.options,
      inputs: part.inputRoles,
      meta: VideoGenerationJobMetadata(
        jobId: part.jobId,
        jobState: VideoJobState.downloading,
        providerKey: part.providerKey,
        modelId: part.modelId,
        userMessageId: part.userMessageId,
        assistantMessageId: assistantMessageId,
        taskId: taskId,
        attempt: part.attempt,
        createdAtMs: part.createdAtMs ?? now,
        updatedAtMs: now,
        submittedAtMs: now,
        progress: part.progress,
        modelName: part.modelName,
      ),
    );
    job.started = true;
    job.cancelToken = CancelToken();
    _jobs[assistantMessageId] = job;
    await _persist(job);
    _notify();
    if (!_paused) unawaited(_pollJob(job));
    return true;
  }

  // ---------------------------------------------------------------------------
  // Cancel
  // ---------------------------------------------------------------------------

  Future<void> cancelAll() async {
    final jobs = _jobs.values.where((j) => !j.finished).toList(growable: false);
    for (final job in jobs) {
      await _cancelJob(job);
    }
  }

  Future<void> cancelForConversation(String conversationId) async {
    final jobs = _jobs.values
        .where((j) => !j.finished && j.conversationId == conversationId)
        .toList(growable: false);
    for (final job in jobs) {
      await _cancelJob(job);
    }
  }

  Future<void> cancelForMessage(String messageId) async {
    _VideoJob? target = _jobs[messageId];
    if (target == null) {
      for (final job in _jobs.values) {
        if (job.finished) continue;
        if (job.assistantMessageId == messageId ||
            job.userMessageId == messageId) {
          target = job;
          break;
        }
      }
    }
    if (target != null) await _cancelJob(target);
  }

  Future<void> _cancelJob(_VideoJob job) async {
    if (job.finished) return;
    // Mark requested before any await so polling/download loops stop.
    job.cancelRequested = true;
    job.timer?.cancel();
    job.timer = null;
    final token = job.cancelToken;
    final downloadToken = job.downloadToken;
    for (final t in <CancelToken?>[token, downloadToken]) {
      if (t != null && !t.isCancelled) {
        try {
          t.cancel('user_cancelled');
        } catch (_) {}
      }
      if (t != null) {
        final clients = _clientsByToken.remove(t);
        if (clients != null) {
          for (final client in clients.toList(growable: false)) {
            try {
              client.close();
            } catch (_) {}
          }
        }
      }
    }
    final taskId = job.meta.taskId;
    if (taskId == null || taskId.isEmpty) {
      await _finishJob(
        job,
        state: VideoJobState.cancelled,
        error: const VideoGenerationError(code: 'video_cancelled'),
      );
      return;
    }
    final cfg = _lookupConfig(job.meta.providerKey);
    final caps = cfg == null ? null : _capsForJob(cfg, job.meta.modelId);
    if (cfg != null && (caps?.supportsCancel ?? true)) {
      try {
        await _adapter.cancelTask(
          VideoTaskHandle(
            providerKey: job.meta.providerKey,
            modelId: job.meta.modelId,
            taskId: taskId,
            baseUrl: cfg.baseUrl,
          ),
        );
      } catch (_) {}
    }
    await _finishJob(
      job,
      state: VideoJobState.cancelled,
      error: const VideoGenerationError(code: 'video_cancelled'),
    );
  }

  // ---------------------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------------------

  void pause() {
    if (_paused) return;
    _paused = true;
    for (final job in _jobs.values) {
      job.timer?.cancel();
      job.timer = null;
    }
  }

  void resume() {
    if (!_paused) return;
    _paused = false;
    if (_disposed) return;
    _resumeActiveQueries();
    _schedule();
  }

  void _resumeActiveQueries() {
    for (final job in _jobs.values.toList(growable: false)) {
      if (job.finished || job.cancelRequested) continue;
      if (!job.started) continue;
      if (job.queryInFlight || job.downloadInFlight) continue;
      if (job.timer != null) continue;
      final taskId = job.meta.taskId;
      if (taskId == null || taskId.isEmpty) continue;
      unawaited(_pollJob(job));
    }
  }

  // ---------------------------------------------------------------------------
  // Persistence helpers
  // ---------------------------------------------------------------------------

  ProviderConfig? _lookupConfig(String providerKey) {
    try {
      return _configLookup(providerKey);
    } catch (_) {
      return null;
    }
  }

  VideoModelCapabilities? _capsForJob(ProviderConfig cfg, String modelId) {
    final family = VideoModelRegistry.seedanceFamily(cfg, modelId);
    if (family == null) return null;
    return SeedanceModels.capabilitiesForFamily(family);
  }

  int _nowMs() => _clock().millisecondsSinceEpoch;

  Future<void> _finishJob(
    _VideoJob job, {
    required VideoJobState state,
    VideoGenerationError? error,
    bool clearError = false,
  }) async {
    if (job.finished) return;
    job.finished = true;
    job.timer?.cancel();
    job.timer = null;
    job.meta = job.meta.copyWith(
      jobState: state,
      updatedAtMs: _nowMs(),
      error: error,
      clearError: clearError,
    );
    if (state == VideoJobState.succeeded) {
      job.meta = job.meta.copyWith(progress: 100);
      _completedUnseenConversations.add(job.conversationId);
    }
    _jobs.remove(job.assistantMessageId);
    await _persist(job);
    _notify();
    _schedule();
  }

  Future<void> _persist(_VideoJob job, {bool throwOnError = false}) async {
    final state = job.meta.jobState;
    final status = videoPartStatusForState(state);
    String? content;
    if (state == VideoJobState.succeeded) {
      final result =
          job.result ??
          VideoGenerationResult(
            path: job.meta.resultPath ?? '',
            posterPath: job.meta.posterPath,
            durationSec: job.options.durationSec,
            resolution: job.options.resolution,
            ratio: job.options.aspectRatio,
          );
      content = jsonEncode(result.toJson());
    }
    final args = encodeVideoGenerationArguments(
      prompt: job.prompt,
      providerKey: job.meta.providerKey,
      modelId: job.meta.modelId,
      options: job.options,
      inputs: job.inputs,
    );
    final metadata = jsonEncode(job.meta.toJson());
    try {
      await _chatService.upsertVideoGenerationPart(
        assistantMessageId: job.assistantMessageId,
        argumentsJson: args,
        metadataJson: metadata,
        status: status,
        content: content,
      );
    } catch (error, stackTrace) {
      FlutterLogger.log(
        'video part persist failed (${job.assistantMessageId}): $error\n$stackTrace',
        tag: 'video',
      );
      if (throwOnError) rethrow;
    }
  }

  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    if (identical(active, this)) active = null;
    for (final job in _jobs.values) {
      job.timer?.cancel();
      job.timer = null;
    }
    super.dispose();
  }
}
