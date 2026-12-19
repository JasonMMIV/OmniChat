// Provider-agnostic video generation contracts.
//
// Everything the UI knows about a video model comes from
// [VideoModelCapabilities]; everything a video adapter produces is normalized
// into [VideoTaskSnapshot]. The UI never talks to a provider protocol directly.

import 'package:dio/dio.dart' show CancelToken;

/// First (and only) video protocol in v1: Volcengine Ark Seedance tasks API.
const String kVideoProtocolArk = 'ark_video';

/// Per-model override key selecting the video protocol (Advanced settings).
const String kVideoProtocolOverrideKey = 'videoProtocol';

/// Inline source-image byte budgets (raw file bytes, not base64). Mirrors
/// `ImageGenerationWire.jsonSource*` so the UI and the adapter share one rule.
const int kVideoSourceMaxSingleBytes = 10 * 1024 * 1024;
const int kVideoSourceMaxTotalBytes = 20 * 1024 * 1024;

/// Conservative prompt cap until a real-provider spike confirms the limit.
const int kVideoDefaultMaxPromptChars = 4000;

/// Role of one input image in a video request.
enum VideoSourceRole {
  firstFrame('first_frame'),
  lastFrame('last_frame'),
  referenceImage('reference_image');

  const VideoSourceRole(this.wireName);
  final String wireName;

  static VideoSourceRole? tryParse(Object? raw) {
    final value = (raw ?? '').toString().trim();
    for (final role in values) {
      if (role.wireName == value || role.name == value) return role;
    }
    return null;
  }
}

/// How the composer uses attached images.
enum VideoInputMode { textToVideo, frames, references }

/// Capability descriptor for one video-output model. All composer controls
/// (ratio / duration / resolution / source roles) are built from this.
class VideoModelCapabilities {
  const VideoModelCapabilities({
    this.protocol = kVideoProtocolArk,
    this.supportsTextToVideo = true,
    this.requiresFirstFrame = false,
    this.supportsFirstFrame = true,
    this.supportsLastFrame = false,
    this.framesExcludeReferences = true,
    this.framesUseAutomaticRatio = false,
    this.maxReferenceImages = 0,
    this.aspectRatios = const <String>['auto', '16:9', '9:16', '1:1'],
    this.durations = const <int>[5],
    this.resolutions = const <String>['720p'],
    this.supportsCancel = true,
    this.maxPromptChars = kVideoDefaultMaxPromptChars,
  });

  final String protocol;
  final bool supportsTextToVideo;
  final bool requiresFirstFrame;
  final bool supportsFirstFrame;
  final bool supportsLastFrame;

  /// First/last frame inputs and reference images cannot be mixed.
  final bool framesExcludeReferences;

  /// With a first frame present the ratio locks to `adaptive`.
  final bool framesUseAutomaticRatio;
  final int maxReferenceImages;
  final List<String> aspectRatios;
  final List<int> durations;
  final List<String> resolutions;
  final bool supportsCancel;
  final int maxPromptChars;

  bool get supportsAnyImage =>
      supportsFirstFrame || supportsLastFrame || maxReferenceImages > 0;

  bool get supportsFrames => supportsFirstFrame || supportsLastFrame;

  bool supportsRole(VideoSourceRole role) {
    switch (role) {
      case VideoSourceRole.firstFrame:
        return supportsFirstFrame;
      case VideoSourceRole.lastFrame:
        return supportsLastFrame;
      case VideoSourceRole.referenceImage:
        return maxReferenceImages > 0;
    }
  }

  bool isValidRatio(String? value) =>
      value != null && aspectRatios.contains(value.trim());

  bool isValidDuration(int? value) =>
      value != null && durations.contains(value);

  bool isValidResolution(String? value) =>
      value != null && resolutions.contains(value.trim());

  /// Safe defaults used when switching models or starting a fresh draft.
  String defaultAspectRatio() =>
      aspectRatios.contains('16:9') ? '16:9' : aspectRatios.first;

  int defaultDuration() {
    if (durations.contains(5)) return 5;
    if (durations.contains(4)) return 4;
    return durations.first;
  }

  String defaultResolution() {
    if (resolutions.contains('720p')) return '720p';
    return resolutions.first;
  }
}

/// One input image attached to a request.
class VideoGenerationInput {
  const VideoGenerationInput({
    required this.role,
    required this.path,
    this.mime,
    this.sizeBytes,
  });

  final VideoSourceRole role;
  final String path;
  final String? mime;
  final int? sizeBytes;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'role': role.wireName,
    'path': path,
    if (mime != null) 'mime': mime,
    if (sizeBytes != null) 'sizeBytes': sizeBytes,
  };

  static VideoGenerationInput? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final role = VideoSourceRole.tryParse(raw['role']);
    final path = (raw['path'] ?? '').toString().trim();
    if (role == null || path.isEmpty) return null;
    final size = raw['sizeBytes'];
    return VideoGenerationInput(
      role: role,
      path: path,
      mime: raw['mime']?.toString(),
      sizeBytes: size is num ? size.toInt() : null,
    );
  }
}

/// The validated option snapshot of one job (arguments_json).
class VideoGenerationOptions {
  const VideoGenerationOptions({
    this.aspectRatio,
    this.durationSec,
    this.resolution,
    this.mode = 'text',
    this.modelName,
  });

  final String? aspectRatio;
  final int? durationSec;
  final String? resolution;

  /// `text` / `frames` / `references`.
  final String mode;
  final String? modelName;

  Map<String, dynamic> toJson() => <String, dynamic>{
    if (aspectRatio != null) 'aspectRatio': aspectRatio,
    if (durationSec != null) 'durationSec': durationSec,
    if (resolution != null) 'resolution': resolution,
    'mode': mode,
    if (modelName != null) 'modelName': modelName,
  };

  static VideoGenerationOptions fromJson(Object? raw) {
    if (raw is! Map) return const VideoGenerationOptions();
    int? intOf(Object? v) => v is num ? v.toInt() : int.tryParse('$v');
    String? strOf(Object? v) {
      final text = (v ?? '').toString().trim();
      return text.isEmpty ? null : text;
    }

    return VideoGenerationOptions(
      aspectRatio: strOf(raw['aspectRatio']),
      durationSec: intOf(raw['durationSec']),
      resolution: strOf(raw['resolution']),
      mode: strOf(raw['mode']) ?? 'text',
      modelName: strOf(raw['modelName']),
    );
  }

  VideoGenerationOptions copyWith({
    String? aspectRatio,
    int? durationSec,
    String? resolution,
    String? mode,
    String? modelName,
  }) => VideoGenerationOptions(
    aspectRatio: aspectRatio ?? this.aspectRatio,
    durationSec: durationSec ?? this.durationSec,
    resolution: resolution ?? this.resolution,
    mode: mode ?? this.mode,
    modelName: modelName ?? this.modelName,
  );
}

/// Persisted job state (metadata_json.jobState).
enum VideoJobState {
  localQueued('local_queued'),
  submitting('submitting'),
  remoteQueued('remote_queued'),
  running('running'),
  downloading('downloading'),
  succeeded('succeeded'),
  failed('failed'),
  cancelled('cancelled'),
  interrupted('interrupted');

  const VideoJobState(this.wire);
  final String wire;

  static VideoJobState tryParse(Object? raw) {
    final value = (raw ?? '').toString().trim();
    if (value == 'generating') return VideoJobState.running;
    for (final state in values) {
      if (state.wire == value || state.name == value) return state;
    }
    return VideoJobState.interrupted;
  }

  bool get isTerminal =>
      this == succeeded ||
      this == failed ||
      this == cancelled ||
      this == interrupted;

  bool get isActive => !isTerminal;

  bool get hasRemoteTask =>
      this == remoteQueued ||
      this == running ||
      this == downloading ||
      this == succeeded;

  /// Normalized state shown by the UI.
  VideoJobStage get stage {
    switch (this) {
      case localQueued:
      case remoteQueued:
        return VideoJobStage.queued;
      case submitting:
        return VideoJobStage.submitting;
      case running:
        return VideoJobStage.generating;
      case downloading:
        return VideoJobStage.downloading;
      case succeeded:
        return VideoJobStage.succeeded;
      case failed:
        return VideoJobStage.failed;
      case cancelled:
        return VideoJobStage.cancelled;
      case interrupted:
        return VideoJobStage.interrupted;
    }
  }
}

/// Normalized UI stage (provider state names never reach the UI).
enum VideoJobStage {
  queued,
  submitting,
  generating,
  downloading,
  succeeded,
  failed,
  cancelled,
  interrupted,
}

/// Part status mapping onto the closed `message_parts.status` set.
String videoPartStatusForState(VideoJobState state) {
  switch (state) {
    case VideoJobState.succeeded:
      return 'completed';
    case VideoJobState.failed:
    case VideoJobState.cancelled:
    case VideoJobState.interrupted:
      return 'interrupted';
    default:
      return 'pending';
  }
}

/// Error category used by the UI to choose one friendly localized string.
enum VideoErrorCategory {
  auth,
  quota,
  rateLimit,
  invalidRequest,
  moderation,
  providerFailed,
  timeout,
  expired,
  downloadBlocked,
  tooLarge,
  unsupportedFormat,
  writeFailed,
  cancelled,
  interrupted,
  modelUnavailable,
  unknown,
}

class VideoGenerationError {
  const VideoGenerationError({
    required this.code,
    this.message = '',
    this.retryable = false,
  });

  final String code;
  final String message;
  final bool retryable;

  VideoErrorCategory get category => videoErrorCategoryForCode(code);

  Map<String, dynamic> toJson() => <String, dynamic>{
    'code': code,
    if (message.isNotEmpty) 'message': message,
    'retryable': retryable,
  };

  static VideoGenerationError? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final code = (raw['code'] ?? '').toString().trim();
    if (code.isEmpty) return null;
    return VideoGenerationError(
      code: code,
      message: (raw['message'] ?? '').toString(),
      retryable: raw['retryable'] == true,
    );
  }

  static VideoGenerationError fromStatus(int statusCode, {String detail = ''}) {
    if (statusCode == 401 || statusCode == 403) {
      return VideoGenerationError(
        code: 'video_auth',
        message: detail,
        retryable: false,
      );
    }
    if (statusCode == 402) {
      return VideoGenerationError(
        code: 'video_quota',
        message: detail,
        retryable: false,
      );
    }
    if (statusCode == 429) {
      return VideoGenerationError(
        code: 'video_rate_limit',
        message: detail,
        retryable: true,
      );
    }
    if (statusCode == 408 || statusCode >= 500) {
      return VideoGenerationError(
        code: 'video_timeout',
        message: detail,
        retryable: true,
      );
    }
    if (statusCode >= 400 && statusCode < 500) {
      return VideoGenerationError(
        code: 'video_invalid_request',
        message: detail,
        retryable: false,
      );
    }
    return VideoGenerationError(
      code: 'video_provider_failed',
      message: detail,
      retryable: false,
    );
  }
}

VideoErrorCategory videoErrorCategoryForCode(String code) {
  switch (code) {
    case 'video_auth':
    case 'image_auth_expired':
      return VideoErrorCategory.auth;
    case 'video_quota':
    case 'image_quota_exhausted':
      return VideoErrorCategory.quota;
    case 'video_rate_limit':
      return VideoErrorCategory.rateLimit;
    case 'video_invalid_request':
    case 'option_not_supported':
    case 'video_source_too_large':
      return VideoErrorCategory.invalidRequest;
    case 'video_moderation':
      return VideoErrorCategory.moderation;
    case 'video_timeout':
    case 'video_task_timeout':
      return VideoErrorCategory.timeout;
    case 'task_expired':
    case 'video_expired':
      return VideoErrorCategory.expired;
    case 'video_download_blocked':
    case 'image_download_blocked':
      return VideoErrorCategory.downloadBlocked;
    case 'video_too_large':
    case 'image_too_large':
      return VideoErrorCategory.tooLarge;
    case 'video_unsupported_format':
      return VideoErrorCategory.unsupportedFormat;
    case 'video_write_failed':
      return VideoErrorCategory.writeFailed;
    case 'video_cancelled':
    case 'cancelled':
      return VideoErrorCategory.cancelled;
    case 'restored_interrupted':
      return VideoErrorCategory.interrupted;
    case 'model_unavailable':
    case 'video_model_unavailable':
      return VideoErrorCategory.modelUnavailable;
    case 'video_provider_failed':
    case 'video_generation_failed':
    case 'video_task_failed':
    case 'video_network_error':
      return VideoErrorCategory.providerFailed;
    default:
      return VideoErrorCategory.unknown;
  }
}

/// Request passed to a [VideoGenerationAdapter].
class VideoTaskRequest {
  const VideoTaskRequest({
    required this.providerKey,
    required this.modelId,
    required this.prompt,
    required this.options,
    this.inputs = const <VideoGenerationInput>[],
    this.capabilities,
  });

  final String providerKey;
  final String modelId;
  final String prompt;
  final VideoGenerationOptions options;
  final List<VideoGenerationInput> inputs;
  final VideoModelCapabilities? capabilities;
}

/// Opaque handle of an accepted remote task (taskId + identity; never keys).
class VideoTaskHandle {
  const VideoTaskHandle({
    required this.providerKey,
    required this.modelId,
    required this.taskId,
    required this.baseUrl,
  });

  final String providerKey;
  final String modelId;
  final String taskId;
  final String baseUrl;
}

/// Remote task status, normalized by the adapter.
enum VideoRemoteStatus {
  queued,
  running,
  succeeded,
  failed,
  cancelled,
  expired,
  unknown,
}

class VideoTaskSnapshot {
  const VideoTaskSnapshot({
    required this.status,
    this.progress,
    this.rawStatus = '',
    this.videoUrl,
    this.posterUrl,
    this.durationSec,
    this.resolution,
    this.ratio,
    this.errorCode,
    this.errorMessage,
    this.errorRetryable = false,
  });

  final VideoRemoteStatus status;

  /// Provider progress 0..100 when it reports a valid value.
  final int? progress;
  final String rawStatus;
  final String? videoUrl;
  final String? posterUrl;
  final String? durationSec;
  final String? resolution;
  final String? ratio;
  final String? errorCode;
  final String? errorMessage;
  final bool errorRetryable;
}

enum VideoCancelResult { cancelledRemote, localOnly, unsupported, failed }

/// Protocol adapter contract. Adapters create / query / cancel tasks only:
/// no queueing, persistence, downloading or UI.
abstract class VideoGenerationAdapter {
  Future<VideoTaskHandle> createTask(
    VideoTaskRequest request, {
    required CancelToken cancelToken,
  });

  Future<VideoTaskSnapshot> queryTask(
    VideoTaskHandle handle, {
    required CancelToken cancelToken,
  });

  Future<VideoCancelResult> cancelTask(VideoTaskHandle handle);
}

/// Error thrown by adapters and the job service.
class VideoTaskException implements Exception {
  const VideoTaskException(
    this.code, [
    this.message = '',
    this.httpStatus,
    this.retryAfterSeconds,
  ]);

  final String code;
  final String message;
  final int? httpStatus;
  final int? retryAfterSeconds;

  bool get retryable =>
      videoErrorCategoryForCode(code) == VideoErrorCategory.rateLimit ||
      code == 'video_timeout' ||
      code == 'video_rate_limit';

  VideoGenerationError toError() =>
      VideoGenerationError(code: code, message: message, retryable: retryable);

  @override
  String toString() => message.isEmpty
      ? 'VideoTaskException($code)'
      : 'VideoTaskException($code): $message';
}

/// Result metadata stored in `message_parts.content` for completed jobs.
class VideoGenerationResult {
  const VideoGenerationResult({
    required this.path,
    this.posterPath,
    this.mime = 'video/mp4',
    this.durationSec,
    this.resolution,
    this.ratio,
    this.bytes,
    this.sha256,
  });

  final String path;
  final String? posterPath;
  final String mime;
  final int? durationSec;
  final String? resolution;
  final String? ratio;
  final int? bytes;
  final String? sha256;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'path': path,
    if (posterPath != null) 'posterPath': posterPath,
    'mime': mime,
    if (durationSec != null) 'durationSec': durationSec,
    if (resolution != null) 'resolution': resolution,
    if (ratio != null) 'ratio': ratio,
    if (bytes != null) 'bytes': bytes,
    if (sha256 != null) 'sha256': sha256,
  };

  static VideoGenerationResult? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final path = (raw['path'] ?? '').toString().trim();
    if (path.isEmpty) return null;
    int? intOf(Object? v) => v is num ? v.toInt() : int.tryParse('$v');
    return VideoGenerationResult(
      path: path,
      posterPath: (raw['posterPath'] ?? '').toString().trim().isEmpty
          ? null
          : raw['posterPath'].toString(),
      mime: (raw['mime'] ?? 'video/mp4').toString(),
      durationSec: intOf(raw['durationSec']),
      resolution: raw['resolution']?.toString(),
      ratio: raw['ratio']?.toString(),
      bytes: intOf(raw['bytes']),
      sha256: raw['sha256']?.toString(),
    );
  }
}

/// Persisted job metadata (metadata_json).
class VideoGenerationJobMetadata {
  const VideoGenerationJobMetadata({
    required this.jobId,
    required this.jobState,
    required this.providerKey,
    required this.modelId,
    required this.userMessageId,
    this.taskId,
    this.assistantMessageId,
    this.attempt = 1,
    this.createdAtMs = 0,
    this.updatedAtMs = 0,
    this.submittedAtMs,
    this.progress,
    this.error,
    this.resultPath,
    this.posterPath,
    this.remoteStatus = '',
    this.modelName,
  });

  final String jobId;
  final VideoJobState jobState;
  final String providerKey;
  final String modelId;
  final String userMessageId;
  final String? taskId;
  final String? assistantMessageId;
  final int attempt;
  final int createdAtMs;
  final int updatedAtMs;
  final int? submittedAtMs;
  final int? progress;
  final VideoGenerationError? error;
  final String? resultPath;
  final String? posterPath;
  final String remoteStatus;
  final String? modelName;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'jobId': jobId,
    'jobState': jobState.wire,
    'providerKey': providerKey,
    'modelId': modelId,
    'userMessageId': userMessageId,
    if (taskId != null && taskId!.isNotEmpty) 'taskId': taskId,
    if (assistantMessageId != null) 'assistantMessageId': assistantMessageId,
    'attempt': attempt,
    'createdAt': createdAtMs,
    'updatedAt': updatedAtMs,
    if (submittedAtMs != null) 'submittedAt': submittedAtMs,
    if (progress != null) 'progress': progress,
    if (error != null) 'error': error!.toJson(),
    if (resultPath != null) 'resultPath': resultPath,
    if (posterPath != null) 'posterPath': posterPath,
    if (remoteStatus.isNotEmpty) 'remoteStatus': remoteStatus,
    if (modelName != null) 'modelName': modelName,
  };

  static VideoGenerationJobMetadata fromJson(
    Map<String, dynamic> json, {
    required String fallbackMessageId,
    required String fallbackJobId,
  }) {
    int intOf(Object? v, int fallback) =>
        v is num ? v.toInt() : int.tryParse('$v') ?? fallback;
    final jobId = (json['jobId'] ?? '').toString().trim();
    final userMessageId = (json['userMessageId'] ?? '').toString().trim();
    return VideoGenerationJobMetadata(
      jobId: jobId.isEmpty ? fallbackJobId : jobId,
      jobState: VideoJobState.tryParse(json['jobState']),
      providerKey: (json['providerKey'] ?? '').toString(),
      modelId: (json['modelId'] ?? '').toString(),
      userMessageId: userMessageId,
      taskId: (json['taskId'] ?? '').toString().trim().isEmpty
          ? null
          : json['taskId'].toString(),
      assistantMessageId: json['assistantMessageId']?.toString(),
      attempt: intOf(json['attempt'], 1),
      createdAtMs: intOf(json['createdAt'], 0),
      updatedAtMs: intOf(json['updatedAt'], 0),
      submittedAtMs: json['submittedAt'] == null
          ? null
          : intOf(json['submittedAt'], 0),
      progress: json['progress'] == null ? null : intOf(json['progress'], 0),
      error: VideoGenerationError.tryFromJson(json['error']),
      resultPath: json['resultPath']?.toString(),
      posterPath: json['posterPath']?.toString(),
      remoteStatus: (json['remoteStatus'] ?? '').toString(),
      modelName: json['modelName']?.toString(),
    );
  }

  VideoGenerationJobMetadata copyWith({
    VideoJobState? jobState,
    String? taskId,
    int? updatedAtMs,
    int? submittedAtMs,
    int? progress,
    VideoGenerationError? error,
    bool clearError = false,
    String? resultPath,
    String? posterPath,
    String? remoteStatus,
    String? modelName,
  }) => VideoGenerationJobMetadata(
    jobId: jobId,
    jobState: jobState ?? this.jobState,
    providerKey: providerKey,
    modelId: modelId,
    userMessageId: userMessageId,
    taskId: taskId ?? this.taskId,
    assistantMessageId: assistantMessageId,
    attempt: attempt,
    createdAtMs: createdAtMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    submittedAtMs: submittedAtMs ?? this.submittedAtMs,
    progress: progress ?? this.progress,
    error: clearError ? null : (error ?? this.error),
    resultPath: resultPath ?? this.resultPath,
    posterPath: posterPath ?? this.posterPath,
    remoteStatus: remoteStatus ?? this.remoteStatus,
    modelName: modelName ?? this.modelName,
  );
}

/// UI-facing DTO decoded from a `message_parts(kind='video_generation')` row.
class VideoGenerationUIPart {
  const VideoGenerationUIPart({
    required this.messageId,
    required this.jobId,
    required this.status,
    required this.jobState,
    required this.userMessageId,
    required this.prompt,
    required this.modelId,
    required this.providerKey,
    required this.options,
    required this.inputRoles,
    this.resultPath,
    this.posterPath,
    this.error,
    this.progress,
    this.taskId,
    this.createdAtMs,
    this.updatedAtMs,
    this.attempt = 1,
    this.modelName,
  });

  final String messageId;
  final String jobId;

  /// The user prompt message of this video turn (context exclusion pairing).
  final String userMessageId;

  /// Raw part status: `pending` / `completed` / `interrupted`.
  final String status;
  final VideoJobState jobState;
  final String prompt;
  final String modelId;
  final String providerKey;
  final VideoGenerationOptions options;
  final List<VideoGenerationInput> inputRoles;
  final String? resultPath;
  final String? posterPath;
  final VideoGenerationError? error;
  final int? progress;
  final String? taskId;
  final int? createdAtMs;
  final int? updatedAtMs;
  final int attempt;
  final String? modelName;

  bool get isTerminal => jobState.isTerminal;
  VideoJobStage get stage => jobState.stage;
}
