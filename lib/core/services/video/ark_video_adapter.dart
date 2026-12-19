// Volcengine Ark / Seedance video protocol adapter.
//
// Endpoints (base normalized to end with `/api/v3`):
//   POST   {base}/contents/generations/tasks
//   GET    {base}/contents/generations/tasks/{id}
//   DELETE {base}/contents/generations/tasks/{id}
//
// The adapter only creates / queries / cancels remote tasks. Queueing,
// persistence, downloading and UI all live in the application layer.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;

import '../../providers/settings_provider.dart';
import '../api/api_request_encoding.dart';
import '../api/chat_api_service.dart';
import '../api/image_generation_result.dart';
import '../api/image_generation_wire.dart';
import '../api/model_override_values.dart';
import 'video_model_capabilities.dart';
import 'video_model_registry.dart';

typedef VideoHttpClientFactory = http.Client Function(ProviderConfig cfg);
typedef VideoProviderConfigLookup = ProviderConfig Function(String providerKey);

abstract final class ArkVideoEndpoints {
  ArkVideoEndpoints._();

  /// Normalizes [baseUrl] to end with `/api/v3`; returns null when unusable.
  static Uri? baseUri(String baseUrl) {
    var base = baseUrl.trim();
    while (base.endsWith('/')) {
      base = base.substring(0, base.length - 1);
    }
    if (base.isEmpty) return null;
    final parsed = Uri.tryParse(base);
    if (parsed == null) return null;
    if (parsed.scheme != 'http' && parsed.scheme != 'https') return null;
    if (parsed.userInfo.isNotEmpty) return null;
    if (!base.toLowerCase().endsWith('/api/v3')) {
      base = '$base/api/v3';
    }
    return Uri.tryParse(base);
  }

  static Uri? tasksUri(String baseUrl) {
    final base = baseUri(baseUrl);
    return base == null
        ? null
        : base.replace(path: '${base.path}/contents/generations/tasks');
  }

  static Uri? taskUri(String baseUrl, String taskId) {
    final base = baseUri(baseUrl);
    if (base == null) return null;
    return base.replace(
      path:
          '${base.path}/contents/generations/tasks/${Uri.encodeComponent(taskId)}',
    );
  }
}

class ArkVideoAdapter implements VideoGenerationAdapter {
  ArkVideoAdapter({
    VideoHttpClientFactory? clientFactory,
    this.configLookup,
    this.activeClients,
    this.activeClientsByToken,
    this.requestTimeout = const Duration(seconds: 120),
    this.cancelTimeout = const Duration(seconds: 5),
  }) : clientFactory = clientFactory ?? ChatApiService.clientForTool;

  final VideoHttpClientFactory clientFactory;
  final VideoProviderConfigLookup? configLookup;

  /// Clients registered here are closed by the job manager on cancel/Stop.
  final Set<http.Client>? activeClients;

  /// Per-cancel-token clients, so cancelling one job only closes its own
  /// in-flight client and never disturbs another active job.
  final Map<CancelToken, Set<http.Client>>? activeClientsByToken;
  final Duration requestTimeout;
  final Duration cancelTimeout;

  /// Test seam: local fake servers live on loopback, which the SSRF guard
  /// rejects by default. Reset to false after the test.
  @visibleForTesting
  static bool debugAllowPrivateHosts = false;

  static bool isAllowedVideoUrl(Uri uri) {
    return (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty;
  }

  // ---------------------------------------------------------------------------
  // Create
  // ---------------------------------------------------------------------------

  @override
  Future<VideoTaskHandle> createTask(
    VideoTaskRequest request, {
    required CancelToken cancelToken,
  }) async {
    final cfg = _requireConfig(request.providerKey);
    final caps =
        request.capabilities ??
        VideoModelRegistry.capabilitiesFor(cfg, request.modelId);
    if (caps == null) {
      throw const VideoTaskException(
        'option_not_supported',
        'The selected model is not a supported video-output model.',
      );
    }
    final body = await buildCreateBody(
      cfg: cfg,
      request: request,
      capabilities: caps,
    );
    final uri = ArkVideoEndpoints.tasksUri(cfg.baseUrl);
    if (uri == null) {
      throw const VideoTaskException(
        'video_invalid_request',
        'The provider base URL cannot be used for Ark video tasks.',
      );
    }
    final Uint8ListLike encoded;
    try {
      encoded = ApiRequestEncoding.encodeJsonBody(body);
    } on ApiRequestTooLargeException {
      throw const VideoTaskException(
        'video_source_too_large',
        'The request body exceeds the 32 MB JSON limit.',
      );
    }

    final client = clientFactory(cfg);
    activeClients?.add(client);
    activeClientsByToken
        ?.putIfAbsent(cancelToken, () => <http.Client>{})
        .add(client);
    try {
      if (cancelToken.isCancelled) {
        throw const VideoTaskException('video_cancelled');
      }
      final http.Response response;
      try {
        response = await client
            .post(uri, headers: _headers(cfg, request.modelId), body: encoded)
            .timeout(requestTimeout);
      } on TimeoutException {
        throw const VideoTaskException(
          'video_timeout',
          'The provider did not accept the video task before the timeout.',
        );
      } on http.ClientException catch (e) {
        throw VideoTaskException('video_network_error', _clip(e.message));
      } catch (e) {
        if (cancelToken.isCancelled) {
          throw const VideoTaskException('video_cancelled');
        }
        throw VideoTaskException('video_network_error', _clip(e.toString()));
      }
      _throwIfHttpError(response);
      final map = _decodeJsonObject(response);
      final id = (map['id'] ?? '').toString().trim();
      if (id.isEmpty) {
        throw const VideoTaskException(
          'video_generation_failed',
          'The provider response did not include a task id.',
        );
      }
      return VideoTaskHandle(
        providerKey: cfg.id,
        modelId: request.modelId,
        taskId: id,
        baseUrl: cfg.baseUrl,
      );
    } finally {
      activeClients?.remove(client);
      activeClientsByToken?[cancelToken]?.remove(client);
      try {
        client.close();
      } catch (_) {}
    }
  }

  /// Builds the validated JSON body. Image bytes are read and base64-encoded
  /// in an isolate; raw byte budgets are enforced before encoding and the
  /// final 32 MiB JSON ceiling is enforced by the caller.
  Future<Map<String, dynamic>> buildCreateBody({
    required ProviderConfig cfg,
    required VideoTaskRequest request,
    required VideoModelCapabilities capabilities,
  }) async {
    final prompt = request.prompt;
    if (prompt.trim().isEmpty) {
      throw const VideoTaskException(
        'video_invalid_request',
        'The video prompt must not be empty.',
      );
    }
    if (prompt.length > capabilities.maxPromptChars) {
      throw VideoTaskException(
        'option_not_supported',
        'The prompt exceeds ${capabilities.maxPromptChars} characters.',
      );
    }
    final options = request.options;
    final inputs = request.inputs;

    final firstFrame = inputs
        .where((i) => i.role == VideoSourceRole.firstFrame)
        .toList();
    final lastFrame = inputs
        .where((i) => i.role == VideoSourceRole.lastFrame)
        .toList();
    final references = inputs
        .where((i) => i.role == VideoSourceRole.referenceImage)
        .toList();
    if (firstFrame.length > 1 || lastFrame.length > 1) {
      throw const VideoTaskException(
        'option_not_supported',
        'Only one first frame and one last frame are allowed.',
      );
    }
    if (firstFrame.isNotEmpty && !capabilities.supportsFirstFrame) {
      throw const VideoTaskException(
        'option_not_supported',
        'This model does not accept a first frame.',
      );
    }
    if (lastFrame.isNotEmpty && !capabilities.supportsLastFrame) {
      throw const VideoTaskException(
        'option_not_supported',
        'This model does not accept a last frame.',
      );
    }
    if (references.isNotEmpty &&
        (references.length > capabilities.maxReferenceImages ||
            capabilities.maxReferenceImages == 0)) {
      throw VideoTaskException(
        'option_not_supported',
        'This model accepts at most ${capabilities.maxReferenceImages} '
            'reference images.',
      );
    }
    if (capabilities.framesExcludeReferences &&
        (firstFrame.isNotEmpty || lastFrame.isNotEmpty) &&
        references.isNotEmpty) {
      throw const VideoTaskException(
        'option_not_supported',
        'First/last frames cannot be mixed with reference images.',
      );
    }
    if (capabilities.requiresFirstFrame && firstFrame.isEmpty) {
      throw const VideoTaskException(
        'video_first_frame_required',
        'This model requires a first frame image.',
      );
    }
    if (!capabilities.supportsAnyImage && inputs.isNotEmpty) {
      throw const VideoTaskException(
        'option_not_supported',
        'This text-to-video model does not accept images.',
      );
    }

    String? ratio;
    final rawRatio = options.aspectRatio?.trim();
    if (capabilities.framesUseAutomaticRatio && firstFrame.isNotEmpty) {
      // Locked by the UI; the adapter guards once more.
      ratio = 'adaptive';
    } else if (rawRatio != null && rawRatio.isNotEmpty && rawRatio != 'auto') {
      if (!capabilities.isValidRatio(rawRatio)) {
        throw VideoTaskException(
          'option_not_supported',
          'Aspect ratio $rawRatio is not supported by this model.',
        );
      }
      ratio = rawRatio;
    }

    int? duration;
    if (options.durationSec != null) {
      if (!capabilities.isValidDuration(options.durationSec)) {
        throw VideoTaskException(
          'option_not_supported',
          'Duration ${options.durationSec}s is not supported by this model.',
        );
      }
      duration = options.durationSec;
    }

    String? resolution;
    final rawResolution = options.resolution?.trim();
    if (rawResolution != null && rawResolution.isNotEmpty) {
      if (!capabilities.isValidResolution(rawResolution)) {
        throw VideoTaskException(
          'option_not_supported',
          'Resolution $rawResolution is not supported by this model.',
        );
      }
      resolution = rawResolution;
    }

    final ordered = <VideoGenerationInput>[
      ...firstFrame,
      ...lastFrame,
      ...references,
    ];
    final sizes = <int>[];
    final bytesByPath = <String, List<int>>{};
    for (final input in ordered) {
      final bytes = await _readSourceBytes(input.path);
      sizes.add(bytes.length);
      bytesByPath[input.path] = bytes;
    }
    try {
      ImageGenerationWire.ensureJsonSourceLimits(sizes);
    } on ImageToolException catch (e) {
      throw VideoTaskException(
        e.code == 'image_source_too_large'
            ? 'video_source_too_large'
            : 'video_invalid_request',
        e.detail,
      );
    }

    final content = <Map<String, dynamic>>[
      <String, dynamic>{'type': 'text', 'text': prompt},
    ];
    for (final input in ordered) {
      final bytes = bytesByPath[input.path]!;
      final mime = detectImageMime(
        bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
      );
      if (mime == null) {
        throw const VideoTaskException(
          'video_invalid_request',
          'An attached source image is not a supported PNG/JPEG/WebP image.',
        );
      }
      final encoded = await _base64InIsolate(bytes);
      content.add(<String, dynamic>{
        'type': 'image_url',
        'image_url': <String, dynamic>{'url': 'data:$mime;base64,$encoded'},
        'role': input.role.wireName,
      });
    }

    final apiModelId = resolveApiModelId(cfg, request.modelId);
    return <String, dynamic>{
      'model': apiModelId,
      'content': content,
      if (ratio != null) 'ratio': ratio,
      if (resolution != null) 'resolution': resolution,
      if (duration != null) 'duration': duration,
    };
  }

  // ---------------------------------------------------------------------------
  // Query
  // ---------------------------------------------------------------------------

  @override
  Future<VideoTaskSnapshot> queryTask(
    VideoTaskHandle handle, {
    required CancelToken cancelToken,
  }) async {
    final cfg = _requireConfig(handle.providerKey);
    final uri = ArkVideoEndpoints.taskUri(cfg.baseUrl, handle.taskId);
    if (uri == null) {
      throw const VideoTaskException(
        'video_invalid_request',
        'The provider base URL cannot be used for Ark video tasks.',
      );
    }
    final client = clientFactory(cfg);
    activeClients?.add(client);
    activeClientsByToken
        ?.putIfAbsent(cancelToken, () => <http.Client>{})
        .add(client);
    try {
      if (cancelToken.isCancelled) {
        throw const VideoTaskException('video_cancelled');
      }
      final http.Response response;
      try {
        response = await client
            .get(uri, headers: _headers(cfg, handle.modelId))
            .timeout(requestTimeout);
      } on TimeoutException {
        throw const VideoTaskException(
          'video_timeout',
          'The provider did not answer the task query before the timeout.',
        );
      } on http.ClientException catch (e) {
        throw VideoTaskException('video_timeout', _clip(e.message));
      } catch (e) {
        if (cancelToken.isCancelled) {
          throw const VideoTaskException('video_cancelled');
        }
        throw VideoTaskException('video_timeout', _clip(e.toString()));
      }
      _throwIfHttpError(response);
      final map = _decodeJsonObject(response);
      return parseTaskSnapshot(map);
    } finally {
      activeClients?.remove(client);
      activeClientsByToken?[cancelToken]?.remove(client);
      try {
        client.close();
      } catch (_) {}
    }
  }

  /// Normalizes one Ark task object into a [VideoTaskSnapshot].
  static VideoTaskSnapshot parseTaskSnapshot(Map<String, dynamic> map) {
    final rawStatus = (map['status'] ?? '').toString().trim();
    final status = rawStatus.toLowerCase();
    final contentRaw = map['content'];
    final content = contentRaw is Map
        ? contentRaw.map((k, v) => MapEntry(k.toString(), v))
        : const <String, dynamic>{};
    final errorRaw = map['error'] ?? content['error'];
    String errorMessage = '';
    String errorCode = '';
    if (errorRaw is Map) {
      errorMessage = (errorRaw['message'] ?? '').toString().trim();
      errorCode = (errorRaw['code'] ?? '').toString().trim();
    } else if (errorRaw != null) {
      errorMessage = errorRaw.toString().trim();
    }

    int? progressOf() {
      for (final source in <Object?>[map['progress'], content['progress']]) {
        if (source is num && source >= 0 && source <= 100) {
          return source.round();
        }
      }
      return null;
    }

    String? strOf(Object? v) {
      final text = (v ?? '').toString().trim();
      return text.isEmpty ? null : text;
    }

    switch (status) {
      case 'queued':
        return VideoTaskSnapshot(
          status: VideoRemoteStatus.queued,
          rawStatus: rawStatus,
          progress: progressOf(),
        );
      case 'running':
      case 'processing':
        return VideoTaskSnapshot(
          status: VideoRemoteStatus.running,
          rawStatus: rawStatus,
          progress: progressOf(),
        );
      case 'succeeded':
        final urlRaw = strOf(content['video_url']);
        final videoUri = urlRaw == null ? null : Uri.tryParse(urlRaw);
        if (videoUri == null || !isAllowedVideoUrl(videoUri)) {
          return const VideoTaskSnapshot(
            status: VideoRemoteStatus.failed,
            rawStatus: 'succeeded',
            errorCode: 'video_generation_failed',
            errorMessage: 'The provider returned no usable video URL.',
          );
        }
        String? validHttp(Object? raw) {
          final text = strOf(raw);
          if (text == null) return null;
          final uri = Uri.tryParse(text);
          if (uri == null || !isAllowedVideoUrl(uri)) return null;
          return text;
        }

        final poster =
            validHttp(content['cover_url']) ??
            validHttp(content['first_frame_url']) ??
            validHttp(map['cover_url']) ??
            validHttp(map['first_frame_url']);
        return VideoTaskSnapshot(
          status: VideoRemoteStatus.succeeded,
          rawStatus: rawStatus,
          progress: progressOf(),
          videoUrl: urlRaw,
          posterUrl: poster,
          durationSec: strOf(content['duration'] ?? map['duration']),
          resolution: strOf(content['resolution'] ?? map['resolution']),
          ratio: strOf(content['ratio'] ?? map['ratio']),
        );
      case 'failed':
      case 'canceled':
      case 'cancelled':
      case 'expired':
        final isExpired = status == 'expired';
        final isCancelled = status == 'canceled' || status == 'cancelled';
        final message = errorMessage.isNotEmpty
            ? errorMessage
            : (isExpired
                  ? 'The provider task expired.'
                  : (isCancelled
                        ? 'The provider task was cancelled.'
                        : 'The provider reported a failed video task.'));
        return VideoTaskSnapshot(
          status: isExpired
              ? VideoRemoteStatus.expired
              : (isCancelled
                    ? VideoRemoteStatus.cancelled
                    : VideoRemoteStatus.failed),
          rawStatus: rawStatus,
          progress: progressOf(),
          errorCode: isExpired
              ? 'task_expired'
              : (isCancelled ? 'video_cancelled' : 'video_task_failed'),
          errorMessage: _clip(message),
          errorRetryable: false,
        );
      default:
        return VideoTaskSnapshot(
          status: VideoRemoteStatus.unknown,
          rawStatus: rawStatus,
          progress: progressOf(),
          errorCode: errorCode.isEmpty ? null : errorCode,
          errorMessage: errorMessage.isEmpty ? null : _clip(errorMessage),
        );
    }
  }

  // ---------------------------------------------------------------------------
  // Cancel
  // ---------------------------------------------------------------------------

  @override
  Future<VideoCancelResult> cancelTask(VideoTaskHandle handle) async {
    ProviderConfig cfg;
    try {
      cfg = _requireConfig(handle.providerKey);
    } catch (_) {
      return VideoCancelResult.failed;
    }
    final uri = ArkVideoEndpoints.taskUri(cfg.baseUrl, handle.taskId);
    if (uri == null) return VideoCancelResult.failed;
    // A fresh proxy-aware client with its own timeout; never reuse the OAuth
    // or provider-session clients. Redirects are not followed and the response
    // is ignored.
    final client = clientFactory(cfg);
    activeClients?.add(client);
    try {
      final request = http.Request('DELETE', uri)
        ..followRedirects = false
        ..headers.addAll(_headers(cfg, handle.modelId));
      final streamed = await client.send(request).timeout(cancelTimeout);
      try {
        await streamed.stream.drain<void>().timeout(cancelTimeout);
      } catch (_) {}
      if (streamed.statusCode >= 200 && streamed.statusCode < 300) {
        return VideoCancelResult.cancelledRemote;
      }
      return VideoCancelResult.localOnly;
    } catch (_) {
      return VideoCancelResult.localOnly;
    } finally {
      activeClients?.remove(client);
      try {
        client.close();
      } catch (_) {}
    }
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  ProviderConfig _requireConfig(String providerKey) {
    final lookup = configLookup;
    if (lookup == null) {
      throw const VideoTaskException(
        'model_unavailable',
        'Provider configuration is not available.',
      );
    }
    try {
      return lookup(providerKey);
    } catch (_) {
      throw const VideoTaskException(
        'model_unavailable',
        'The selected video provider is no longer available.',
      );
    }
  }

  Map<String, String> _headers(ProviderConfig cfg, String modelId) {
    final out = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    final key = cfg.apiKey.trim();
    if (key.isNotEmpty) out['Authorization'] = 'Bearer $key';
    out.addAll(resolveCustomHeaders(cfg, modelId));
    return out;
  }

  Future<List<int>> _readSourceBytes(String path) async {
    final lower = path.toLowerCase();
    if (lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        lower.startsWith('data:') ||
        lower.startsWith('file:') ||
        path.startsWith('\\\\')) {
      throw const VideoTaskException(
        'video_invalid_request',
        'Video source images must be local files.',
      );
    }
    final file = File(path);
    try {
      if (!await file.exists()) {
        throw const VideoTaskException(
          'video_invalid_request',
          'A source image file no longer exists.',
        );
      }
      final length = await file.length();
      if (length > kVideoSourceMaxSingleBytes) {
        throw const VideoTaskException(
          'video_source_too_large',
          'A source image exceeds the 10 MB limit for this provider.',
        );
      }
      return await file.readAsBytes();
    } on VideoTaskException {
      rethrow;
    } on FileSystemException catch (e) {
      throw VideoTaskException('video_invalid_request', _clip(e.message));
    }
  }

  static Future<String> _base64InIsolate(List<int> bytes) =>
      Isolate.run(() => base64Encode(bytes));

  static void _throwIfHttpError(http.Response response) {
    final status = response.statusCode;
    if (status >= 200 && status < 300) return;
    final retryAfter = _parseRetryAfter(response.headers['retry-after']);
    final detail = _extractErrorMessage(response);
    if (status == 401 || status == 403) {
      throw VideoTaskException('video_auth', detail, status);
    }
    if (status == 402) {
      throw VideoTaskException('video_quota', detail, status);
    }
    if (status == 429) {
      throw VideoTaskException('video_rate_limit', detail, status, retryAfter);
    }
    if (status == 408 || status >= 500) {
      throw VideoTaskException('video_timeout', detail, status, retryAfter);
    }
    if (status == 400 || status == 415 || status == 422) {
      throw VideoTaskException('video_invalid_request', detail, status);
    }
    if (status >= 400 && status < 500) {
      throw VideoTaskException('video_invalid_request', detail, status);
    }
    throw VideoTaskException('video_provider_failed', detail, status);
  }

  static int? _parseRetryAfter(String? raw) {
    final value = (raw ?? '').trim();
    if (value.isEmpty) return null;
    final seconds = int.tryParse(value);
    if (seconds != null && seconds >= 0) return seconds;
    return null;
  }

  /// Extracts a short provider message without ever logging or surfacing the
  /// whole response body.
  static String _extractErrorMessage(http.Response response) {
    try {
      final text = utf8.decode(response.bodyBytes, allowMalformed: true);
      final decoded = jsonDecode(text);
      if (decoded is Map) {
        final error = decoded['error'];
        if (error is Map) {
          final msg = (error['message'] ?? error['code'] ?? '')
              .toString()
              .trim();
          if (msg.isNotEmpty) return _clip(msg);
        }
        final msg = (decoded['message'] ?? decoded['msg'] ?? '')
            .toString()
            .trim();
        if (msg.isNotEmpty) return _clip(msg);
      }
    } catch (_) {}
    return 'HTTP ${response.statusCode}';
  }

  static Map<String, dynamic> _decodeJsonObject(http.Response response) {
    final Object? decoded;
    try {
      final text = utf8.decode(response.bodyBytes, allowMalformed: true);
      decoded = jsonDecode(text);
    } on FormatException {
      throw const VideoTaskException(
        'video_generation_failed',
        'The provider returned a non-JSON response.',
      );
    }
    if (decoded is! Map) {
      throw const VideoTaskException(
        'video_generation_failed',
        'The provider returned a non-object body.',
      );
    }
    return decoded.map((k, v) => MapEntry(k.toString(), v));
  }

  static String _clip(String value) {
    final text = value.trim();
    return text.length <= 300 ? text : '${text.substring(0, 300)}…';
  }
}

/// Local alias keeps the encodeJsonBody call readable above.
typedef Uint8ListLike = List<int>;
