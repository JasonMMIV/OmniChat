// Downloads (or decodes) image results/reference images returned by image APIs.
//
// Provider clients are deliberately NOT reused here: `OAuthHttpClient` and
// `ProviderSessionClient` inject credentials / session headers into every
// request, and a provider result URL often points at a third-party CDN (signed
// OpenRouter / Ark URLs). Reusing them would leak the bearer token to that CDN
// and, on a 401, even trigger a token refresh + retry.
//
// This helper therefore owns its own proxy-only `DioHttpClient` and only
// attaches `Authorization` when the URL origin equals the provider base URL
// origin (the same-origin bearer rule). Once a redirect leaves that origin the
// bearer is permanently disabled for the rest of the redirect chain.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;

import '../../providers/settings_provider.dart';
import '../file/generated_image_store.dart';
import '../network/dio_http_client.dart';
import '../web/ssrf_guard.dart';
import 'image_generation_result.dart';
import 'stream_cancellation.dart';

abstract final class ImageResultFetcher {
  ImageResultFetcher._();

  static const int maxRedirects = 3;
  static const int maxBytes = GeneratedImageStore.maxOutputBytes;
  static const int maxSourceBytes = 10 * 1024 * 1024;
  static const Duration headersTimeout = Duration(seconds: 30);
  static const Duration bodyTimeout = Duration(seconds: 60);

  /// Test seam: local fake servers live on loopback, which the SSRF guard
  /// rejects by default. Reset to false after the test.
  @visibleForTesting
  static bool debugAllowPrivateHosts = false;

  /// Proxy settings for a download-only client (never OAuth/session wrappers).
  static NetworkProxyConfig? _proxyFor(ProviderConfig cfg) {
    if (cfg.proxyEnabled != true) return null;
    final host = (cfg.proxyHost ?? '').trim();
    final portStr = (cfg.proxyPort ?? '').trim();
    if (host.isEmpty || portStr.isEmpty) return null;
    final user = (cfg.proxyUsername ?? '').trim();
    final pass = (cfg.proxyPassword ?? '').trim();
    return NetworkProxyConfig(
      enabled: true,
      host: host,
      port: int.tryParse(portStr) ?? 8080,
      username: user.isEmpty ? null : user,
      password: pass.isEmpty ? null : pass,
    );
  }

  /// A client with proxy support and nothing else: no token, no session header.
  /// Sensitive request URLs and binary response bodies must never reach the
  /// optional RequestLogger log file.
  static http.Client _createClient(
    ProviderConfig cfg, {
    CancelToken? cancelToken,
  }) {
    return DioHttpClient(
      proxy: _proxyFor(cfg),
      cancelToken: cancelToken,
      redactSensitiveBody: true,
      redactSensitiveUrl: true,
    );
  }

  /// Resolves one generated result: `data:` URIs decode locally, http(s) URLs
  /// download through a throw-away proxy-only client.
  ///
  /// [sameOriginBearer] is only sent when the URL origin (scheme + host +
  /// port) equals the provider `baseUrl` origin, and is dropped permanently on
  /// redirect. [cancelToken] lets a caller (Stop) abort a slow download.
  /// Throws [ImageToolException] on every failure except caller cancellation,
  /// which throws [StreamCancelledException].
  static Future<({Uint8List bytes, String mime})> fetch(
    String raw, {
    required ProviderConfig cfg,
    String? sameOriginBearer,
    SsrfGuard? guard,
    CancelToken? cancelToken,
  }) => _fetch(
    raw,
    cfg: cfg,
    sameOriginBearer: sameOriginBearer,
    guard: guard,
    cancelToken: cancelToken,
    source: false,
  );

  /// Resolves one reference/source image for a native JSON edit endpoint.
  ///
  /// Enforces the stricter single-source JSON budget (10 MiB), source dimension
  /// caps, and PNG/JPEG/WebP magic bytes. The caller still enforces the
  /// combined 20 MiB budget.
  static Future<({Uint8List bytes, String mime})> fetchSource(
    String raw, {
    required ProviderConfig cfg,
    SsrfGuard? guard,
    CancelToken? cancelToken,
    String? sameOriginBearer,
  }) => _fetch(
    raw,
    cfg: cfg,
    sameOriginBearer: sameOriginBearer,
    guard: guard,
    cancelToken: cancelToken,
    source: true,
  );

  static Future<({Uint8List bytes, String mime})> _fetch(
    String raw, {
    required ProviderConfig cfg,
    String? sameOriginBearer,
    SsrfGuard? guard,
    CancelToken? cancelToken,
    required bool source,
  }) async {
    if (cancelToken?.isCancelled == true) {
      throw const StreamCancelledException();
    }
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      throw ImageToolException(
        source ? 'image_source_unsupported' : 'image_generation_failed',
      );
    }
    if (trimmed.toLowerCase().startsWith('data:')) {
      final result = _decodeDataUrl(trimmed, source: source);
      if (cancelToken?.isCancelled == true) {
        throw const StreamCancelledException();
      }
      return result;
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !_isHttpUrl(uri)) {
      throw const ImageToolException('image_download_blocked');
    }

    // The download client owns a private request token so a timeout can abort
    // the underlying Dio request without cancelling a caller's shared stream
    // token. Caller cancellation (Stop) is relayed into this private token.
    final requestToken = CancelToken();
    if (cancelToken != null) {
      void relay() {
        if (!requestToken.isCancelled) {
          requestToken.cancel('caller_cancelled');
        }
      }

      if (cancelToken.isCancelled) {
        relay();
      } else {
        cancelToken.whenCancel.then<void>(
          (_) => relay(),
          onError: (Object _, StackTrace __) => relay(),
        );
      }
    }

    final httpClient = _createClient(cfg, cancelToken: requestToken);
    try {
      return await _download(
        httpClient,
        uri,
        cfg: cfg,
        bearer: sameOriginBearer,
        guard: guard ?? SsrfGuard(allowPrivateHosts: debugAllowPrivateHosts),
        callerCancelToken: cancelToken,
        source: source,
      );
    } finally {
      if (!requestToken.isCancelled) {
        requestToken.cancel('closed');
      }
      httpClient.close();
    }
  }

  /// Decodes a base64 `data:` URI without any network access.
  static ({Uint8List bytes, String mime}) _decodeDataUrl(
    String raw, {
    required bool source,
  }) {
    final comma = raw.indexOf(',');
    if (comma < 0) {
      throw ImageToolException(
        source ? 'image_source_unsupported' : 'image_decode_failed',
      );
    }
    final header = raw.substring(5, comma).toLowerCase();
    if (!header.contains(';base64')) {
      throw ImageToolException(
        source ? 'image_source_unsupported' : 'image_decode_failed',
      );
    }
    final payload = raw.substring(comma + 1).replaceAll(RegExp(r'\s'), '');
    final limit = source ? maxSourceBytes : maxBytes;
    // Bound the decoded size before allocating (base64 packs 3 bytes per 4
    // characters).
    final estimated = (payload.length * 3) ~/ 4;
    if (estimated > limit) {
      throw _tooLarge(source);
    }
    Uint8List bytes;
    try {
      bytes = base64Decode(payload);
    } catch (_) {
      throw ImageToolException(
        source ? 'image_source_unsupported' : 'image_decode_failed',
      );
    }
    return _validateBytes(bytes, source: source);
  }

  static Future<({Uint8List bytes, String mime})> _download(
    http.Client client,
    Uri start, {
    required ProviderConfig cfg,
    String? bearer,
    required SsrfGuard guard,
    CancelToken? callerCancelToken,
    required bool source,
  }) async {
    var current = start;
    var allowBearer =
        bearer != null &&
        bearer.trim().isNotEmpty &&
        _sameOrigin(current, cfg.baseUrl);
    final limit = source ? maxSourceBytes : maxBytes;
    try {
      for (var hop = 0; hop <= maxRedirects; hop++) {
        if (callerCancelToken?.isCancelled == true) {
          throw const StreamCancelledException();
        }
        if (!_isHttpUrl(current) || current.userInfo.isNotEmpty) {
          throw const ImageToolException('image_download_blocked');
        }
        final block = await guard.check(current);
        if (block != null) {
          throw ImageToolException('image_download_blocked', block.reason);
        }
        final request = http.Request('GET', current)..followRedirects = false;
        request.headers['User-Agent'] = 'OmniChat image tool';
        if (allowBearer) {
          request.headers['Authorization'] = 'Bearer ${bearer!.trim()}';
        }
        final streamed = await client.send(request).timeout(headersTimeout);
        final status = streamed.statusCode;
        if (status >= 300 && status < 400) {
          final location = (streamed.headers['location'] ?? '').trim();
          await streamed.stream.drain<void>().timeout(bodyTimeout);
          if (location.isEmpty) {
            throw const ImageToolException('image_download_blocked');
          }
          final next = current.resolve(location);
          if (!_isHttpUrl(next)) {
            throw const ImageToolException('image_download_blocked');
          }
          // Drop the bearer permanently once the chain leaves the provider
          // origin; a later redirect back to the provider must not reattach it.
          if (allowBearer && !_sameOrigin(next, cfg.baseUrl)) {
            allowBearer = false;
          }
          current = next;
          continue;
        }
        if (status < 200 || status >= 300) {
          await streamed.stream.drain<void>().timeout(bodyTimeout);
          throw ImageToolException(
            'image_generation_failed',
            'Image download returned HTTP $status.',
          );
        }
        final builder = BytesBuilder(copy: false);
        await for (final chunk in streamed.stream.timeout(bodyTimeout)) {
          if (callerCancelToken?.isCancelled == true) {
            throw const StreamCancelledException();
          }
          if (builder.length + chunk.length > limit) {
            throw _tooLarge(source);
          }
          builder.add(chunk);
        }
        final result = _validateBytes(builder.takeBytes(), source: source);
        if (callerCancelToken?.isCancelled == true) {
          throw const StreamCancelledException();
        }
        return result;
      }
      throw const ImageToolException('image_download_blocked');
    } on StreamCancelledException {
      rethrow;
    } on ImageToolException {
      if (callerCancelToken?.isCancelled == true) {
        throw const StreamCancelledException();
      }
      rethrow;
    } on TimeoutException {
      if (callerCancelToken?.isCancelled == true) {
        throw const StreamCancelledException();
      }
      throw ImageToolException(
        'image_generation_failed',
        source
            ? 'Reference image download timed out.'
            : 'Image download timed out.',
      );
    } catch (e) {
      if (callerCancelToken?.isCancelled == true) {
        throw const StreamCancelledException();
      }
      throw ImageToolException('image_generation_failed', _clip(e.toString()));
    }
  }

  /// Validates already-decoded output bytes (base64/tool path) with the same
  /// magic-byte and output caps as downloaded results.
  static ({Uint8List bytes, String mime}) validateOutputBytes(
    Uint8List bytes,
  ) => _validateBytes(bytes, source: false);

  /// Validates reference-image bytes with source caps and PNG/JPEG/WebP magic
  /// bytes before inlining them as a JSON Data URI.
  static ({Uint8List bytes, String mime}) validateSourceBytes(
    Uint8List bytes,
  ) => _validateBytes(bytes, source: true);

  /// True when [raw] parses as an http(s) URL on the same scheme/host/port as
  /// [baseUrl]. Used by callers to decide whether resolving a same-origin
  /// bearer is worthwhile.
  static bool isSameOriginUrl(String raw, String baseUrl) {
    final uri = Uri.tryParse(raw.trim());
    return uri != null && _sameOrigin(uri, baseUrl);
  }

  /// GIF is a legitimate chat result even though the generated-image store
  /// only persists PNG / JPEG / WebP.
  static String? _detectGifMime(Uint8List bytes) {
    if (bytes.length >= 6 &&
        bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x38 &&
        (bytes[4] == 0x37 || bytes[4] == 0x39) &&
        bytes[5] == 0x61) {
      return 'image/gif';
    }
    return null;
  }

  /// Magic bytes are authoritative: a server-declared content type can never
  /// promote BMP/HTML/SVG or any other non-whitelisted payload to an accepted
  /// image. Output results accept PNG/JPEG/WebP (+ GIF for chat); reference
  /// sources accept only the three editable formats.
  static ({Uint8List bytes, String mime}) _validateBytes(
    Uint8List bytes, {
    required bool source,
  }) {
    final limit = source ? maxSourceBytes : maxBytes;
    if (bytes.isEmpty) {
      throw ImageToolException(
        source ? 'image_source_unsupported' : 'image_decode_failed',
      );
    }
    if (bytes.length > limit) {
      throw _tooLarge(source);
    }
    final mime =
        detectImageMime(bytes) ?? (source ? null : _detectGifMime(bytes));
    if (mime == null) {
      throw ImageToolException(
        source ? 'image_source_unsupported' : 'image_decode_failed',
      );
    }
    final dims = source
        ? GeneratedImageStore.dimensionsOf(bytes)
        : GeneratedImageStore.outputDimensionsOf(bytes);
    if (dims == null) {
      throw ImageToolException(
        source ? 'image_source_unsupported' : 'image_decode_failed',
      );
    }
    final within = source
        ? GeneratedImageStore.withinLimits(bytes.length, dims.$1, dims.$2)
        : GeneratedImageStore.withinOutputLimits(
            bytes.length,
            dims.$1,
            dims.$2,
          );
    if (!within) {
      throw _tooLarge(source);
    }
    return (bytes: bytes, mime: mime);
  }

  static ImageToolException _tooLarge(bool source) => source
      ? const ImageToolException(
          'image_source_too_large',
          'A source image exceeds the 10 MB limit for this provider.',
        )
      : const ImageToolException('image_too_large');

  static bool _isHttpUrl(Uri uri) =>
      (uri.scheme == 'http' || uri.scheme == 'https') && uri.host.isNotEmpty;

  static bool _sameOrigin(Uri url, String baseUrl) {
    final base = Uri.tryParse(baseUrl.trim());
    if (base == null) return false;
    if (url.userInfo.isNotEmpty || base.userInfo.isNotEmpty) return false;
    if (url.scheme.toLowerCase() != base.scheme.toLowerCase()) return false;
    if (url.host.toLowerCase() != base.host.toLowerCase()) return false;
    int portOf(Uri uri) =>
        uri.hasPort ? uri.port : (uri.scheme == 'https' ? 443 : 80);
    return portOf(url) == portOf(base);
  }

  static String _clip(String value) {
    final text = value.trim();
    return text.length <= 300 ? text : '${text.substring(0, 300)}…';
  }
}
