// Downloads video results and posters with the same security contract as
// `ImageResultFetcher`:
//   * proxy-only client (never OAuth / provider session clients);
//   * http(s) only, no userInfo, SSRF guard re-checked on every hop;
//   * manual redirects, at most 3 hops;
//   * same-origin bearer only, dropped permanently once the chain leaves the
//     provider origin;
//   * streaming `.part` write -> atomic rename, 512 MiB video cap, 10 MiB
//     poster cap, per-mode magic validation.

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../../providers/settings_provider.dart';
import '../api/image_generation_result.dart';
import '../api/stream_cancellation.dart';
import '../file/generated_image_store.dart';
import '../network/dio_http_client.dart';
import '../web/ssrf_guard.dart';
import 'video_model_capabilities.dart';

class VideoDownloadResult {
  const VideoDownloadResult({
    required this.path,
    required this.bytes,
    required this.sha256,
    required this.contentType,
  });

  final String path;
  final int bytes;
  final String sha256;
  final String? contentType;
}

typedef VideoDownloadClientFactory = http.Client Function(
  ProviderConfig cfg,
  CancelToken cancelToken,
);

class VideoResultFetcher {
  VideoResultFetcher({
    VideoDownloadClientFactory? clientFactory,
    SsrfGuard? guard,
    this.headersTimeout = const Duration(seconds: 30),
    this.idleTimeout = const Duration(seconds: 60),
  }) : _clientFactory = clientFactory ?? _defaultClientFactory,
       _guard = guard;

  final VideoDownloadClientFactory _clientFactory;
  final SsrfGuard? _guard;
  final Duration headersTimeout;
  final Duration idleTimeout;

  static const int maxRedirects = 3;
  static const int maxVideoBytes = 512 * 1024 * 1024;
  static const int maxPosterBytes = 10 * 1024 * 1024;

  /// Test seam: local fake servers live on loopback, which the SSRF guard
  /// rejects by default. Reset to false after the test.
  @visibleForTesting
  static bool debugAllowPrivateHosts = false;

  static NetworkProxyConfig? proxyFor(ProviderConfig cfg) {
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

  static http.Client _defaultClientFactory(
    ProviderConfig cfg,
    CancelToken cancelToken,
  ) => DioHttpClient(
    proxy: proxyFor(cfg),
    cancelToken: cancelToken,
    redactSensitiveBody: true,
    redactSensitiveUrl: true,
  );

  /// Streams [url] to `<targetPath>.part` then atomically renames it to
  /// [targetPath]. Validates MP4 magic bytes.
  Future<VideoDownloadResult> downloadVideo({
    required String url,
    required ProviderConfig cfg,
    required String targetPath,
    CancelToken? cancelToken,
    Set<http.Client>? activeClients,
    int maxBytes = maxVideoBytes,
  }) => _download(
    url: url,
    cfg: cfg,
    targetPath: targetPath,
    cancelToken: cancelToken,
    activeClients: activeClients,
    maxBytes: maxBytes,
    poster: false,
  );

  /// Poster/image mode: image magic bytes + basic dimensions, 10 MiB cap.
  Future<VideoDownloadResult> downloadPoster({
    required String url,
    required ProviderConfig cfg,
    required String targetPath,
    CancelToken? cancelToken,
    Set<http.Client>? activeClients,
    int maxBytes = maxPosterBytes,
  }) => _download(
    url: url,
    cfg: cfg,
    targetPath: targetPath,
    cancelToken: cancelToken,
    activeClients: activeClients,
    maxBytes: maxBytes,
    poster: true,
  );

  Future<VideoDownloadResult> _download({
    required String url,
    required ProviderConfig cfg,
    required String targetPath,
    CancelToken? cancelToken,
    Set<http.Client>? activeClients,
    required int maxBytes,
    required bool poster,
  }) async {
    if (cancelToken?.isCancelled == true) {
      throw const StreamCancelledException();
    }
    final trimmed = url.trim();
    final start = Uri.tryParse(trimmed);
    if (start == null || !_isHttpUrl(start) || start.userInfo.isNotEmpty) {
      throw const VideoTaskException(
        'video_download_blocked',
        'The result URL is not a valid http(s) URL.',
      );
    }
    final guard =
        _guard ??
        SsrfGuard(allowPrivateHosts: debugAllowPrivateHosts || _debugGuard);
    var current = start;
    final bearer = cfg.apiKey.trim();
    var allowBearer = bearer.isNotEmpty && _sameOrigin(current, cfg.baseUrl);

    final requestToken = CancelToken();
    if (cancelToken != null) {
      void relay() {
        if (!requestToken.isCancelled) requestToken.cancel('caller_cancelled');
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
    final client = _clientFactory(cfg, requestToken);
    activeClients?.add(client);
    final tempPath = '$targetPath.part';
    final tempFile = File(tempPath);
    IOSink? sink;
    final digestSink = _DigestSink();
    final shaConverter = sha256.startChunkedConversion(digestSink);
    var received = 0;
    try {
      for (var hop = 0; hop <= maxRedirects; hop++) {
        if (cancelToken?.isCancelled == true) {
          throw const StreamCancelledException();
        }
        if (!_isHttpUrl(current) || current.userInfo.isNotEmpty) {
          throw const VideoTaskException(
            'video_download_blocked',
            'The redirect target is not a valid http(s) URL.',
          );
        }
        final block = await guard.check(current);
        if (block != null) {
          throw VideoTaskException('video_download_blocked', block.reason);
        }
        final request = http.Request('GET', current)..followRedirects = false;
        request.headers['User-Agent'] = 'OmniChat video';
        if (allowBearer) {
          request.headers['Authorization'] = 'Bearer $bearer';
        }
        final http.StreamedResponse streamed;
        try {
          streamed = await client.send(request).timeout(headersTimeout);
        } on TimeoutException {
          throw const VideoTaskException(
            'video_timeout',
            'The video download timed out.',
          );
        } on StreamCancelledException {
          rethrow;
        } catch (e) {
          if (cancelToken?.isCancelled == true) {
            throw const StreamCancelledException();
          }
          throw VideoTaskException(
            'video_provider_failed',
            _clip(e.toString()),
          );
        }
        final status = streamed.statusCode;
        if (status >= 300 && status < 400) {
          final location = (streamed.headers['location'] ?? '').trim();
          await streamed.stream.drain<void>().timeout(idleTimeout);
          if (location.isEmpty) {
            throw const VideoTaskException(
              'video_download_blocked',
              'The download redirected without a location.',
            );
          }
          final next = current.resolve(location);
          if (!_isHttpUrl(next)) {
            throw const VideoTaskException(
              'video_download_blocked',
              'The redirect target is not a valid http(s) URL.',
            );
          }
          if (allowBearer && !_sameOrigin(next, cfg.baseUrl)) {
            allowBearer = false;
          }
          current = next;
          continue;
        }
        if (status < 200 || status >= 300) {
          await streamed.stream.drain<void>().timeout(idleTimeout);
          throw VideoTaskException(
            'video_provider_failed',
            'Download returned HTTP $status.',
          );
        }
        final declared = int.tryParse(streamed.headers['content-length'] ?? '');
        if (declared != null && declared > maxBytes) {
          await streamed.stream.drain<void>().timeout(idleTimeout);
          throw const VideoTaskException(
            'video_too_large',
            'The file exceeds the download limit.',
          );
        }
        final parent = Directory(p.dirname(targetPath));
        if (!await parent.exists()) {
          await parent.create(recursive: true);
        }
        sink = tempFile.openWrite();
        final headerProbe = _MagicProbe(poster: poster);
        try {
          await for (final chunk in streamed.stream.timeout(idleTimeout)) {
            if (cancelToken?.isCancelled == true) {
              throw const StreamCancelledException();
            }
            received += chunk.length;
            if (received > maxBytes) {
              throw const VideoTaskException(
                'video_too_large',
                'The file exceeds the download limit.',
              );
            }
            headerProbe.add(chunk);
            shaConverter.add(chunk);
            sink.add(chunk);
          }
          await sink.flush();
          await sink.close();
          sink = null;
        } on TimeoutException {
          throw const VideoTaskException(
            'video_timeout',
            'The video download stalled.',
          );
        }
        if (received == 0) {
          throw const VideoTaskException(
            'video_unsupported_format',
            'The downloaded file is empty.',
          );
        }
        if (!headerProbe.result()) {
          throw const VideoTaskException(
            'video_unsupported_format',
            'The downloaded file is not a supported media file.',
          );
        }
        if (poster) {
          // Full validation of poster image bytes happens after the file is
          // complete and small enough to buffer (<= 10 MiB).
          final bytes = await tempFile.readAsBytes();
          if (!_validatePosterBytes(bytes)) {
            throw const VideoTaskException(
              'video_unsupported_format',
              'The poster is not a supported image.',
            );
          }
        }
        final targetFile = File(targetPath);
        if (await targetFile.exists()) {
          await targetFile.delete();
        }
        await tempFile.rename(targetPath);
        shaConverter.close();
        final hash = digestSink.value.toString();
        return VideoDownloadResult(
          path: targetPath,
          bytes: received,
          sha256: hash,
          contentType: streamed.headers['content-type'],
        );
      }
      throw const VideoTaskException(
        'video_download_blocked',
        'Too many redirects.',
      );
    } on StreamCancelledException {
      await _cleanup(tempFile, sink);
      rethrow;
    } on VideoTaskException {
      await _cleanup(tempFile, sink);
      if (cancelToken?.isCancelled == true) {
        throw const StreamCancelledException();
      }
      rethrow;
    } catch (e) {
      await _cleanup(tempFile, sink);
      if (cancelToken?.isCancelled == true) {
        throw const StreamCancelledException();
      }
      throw VideoTaskException('video_provider_failed', _clip(e.toString()));
    } finally {
      activeClients?.remove(client);
      try {
        client.close();
      } catch (_) {}
    }
  }

  Future<void> _cleanup(File tempFile, IOSink? sink) async {
    try {
      await sink?.close();
    } catch (_) {}
    try {
      if (await tempFile.exists()) await tempFile.delete();
    } catch (_) {}
  }

  static bool _validatePosterBytes(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > maxPosterBytes) return false;
    final mime = detectImageMime(bytes);
    if (mime == null) return false;
    final dims = GeneratedImageStore.dimensionsOf(bytes);
    if (dims == null || dims.$1 <= 0 || dims.$2 <= 0) return false;
    if (dims.$1 > 8192 || dims.$2 > 8192) return false;
    return dims.$1 * dims.$2 <= 40 * 1000 * 1000;
  }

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

  /// Test seam used by fake servers when a custom guard is not injected.
  // ignore: unused_field
  static bool _debugGuard = false;

  @visibleForTesting
  static set debugAllowPrivateHostsGlobal(bool value) => _debugGuard = value;
}

class _DigestSink implements Sink<Digest> {
  Digest? _value;
  Digest get value => _value!;

  @override
  void add(Digest data) {
    _value = data;
  }

  @override
  void close() {}
}

/// Collects the first header bytes needed for media validation.
class _MagicProbe {
  _MagicProbe({required this.poster});

  final bool poster;
  final Uint8List _buffer = Uint8List(64);
  int _length = 0;

  void add(List<int> chunk) {
    if (_length >= _buffer.length) return;
    final remaining = _buffer.length - _length;
    final take = chunk.length < remaining ? chunk.length : remaining;
    _buffer.setRange(_length, _length + take, chunk);
    _length += take;
  }

  bool result() {
    final head = Uint8List.sublistView(_buffer, 0, _length);
    if (poster) {
      return detectImageMime(head) != null;
    }
    // MP4 family: bytes 4..8 are 'ftyp'.
    return head.length >= 8 &&
        head[4] == 0x66 &&
        head[5] == 0x74 &&
        head[6] == 0x79 &&
        head[7] == 0x70;
  }
}
