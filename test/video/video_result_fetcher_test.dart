// Video result fetcher contract: SSRF / redirect / same-origin bearer /
// streaming caps / MP4 vs poster validation / `.part` cleanup / cancel.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/api/stream_cancellation.dart';
import 'package:OmniChat/core/services/video/video_model_capabilities.dart';
import 'package:OmniChat/core/services/video/video_result_fetcher.dart';
import 'package:OmniChat/core/services/web/ssrf_guard.dart';

ProviderConfig _cfg({
  String baseUrl = 'https://ark.example.com/api/v3',
  String apiKey = 'secret-key',
}) => ProviderConfig(
  id: 'ark',
  enabled: true,
  name: 'Ark',
  apiKey: apiKey,
  baseUrl: baseUrl,
  providerType: ProviderKind.openai,
  models: const <String>['seedance-2-5'],
);

/// Minimal MP4-header bytes (`ftyp` at offset 4).
Uint8List _mp4({int extra = 16}) => Uint8List.fromList(<int>[
  0x00, 0x00, 0x00, 0x18,
  0x66, 0x74, 0x79, 0x70, // ftyp
  0x69, 0x73, 0x6F, 0x6D, // isom
  ...List<int>.filled(extra, 0x01),
]);

Uint8List _png() => img.encodePng(img.Image(width: 4, height: 3));

typedef _Handler = Future<http.StreamedResponse> Function(http.BaseRequest req);

class _FakeClient extends http.BaseClient {
  _FakeClient(this.handler);

  final _Handler handler;
  bool closed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      handler(request);

  @override
  void close() {
    closed = true;
  }
}

http.StreamedResponse _response(
  List<int> bytes, {
  int status = 200,
  Map<String, String> headers = const <String, String>{},
  Stream<List<int>>? stream,
}) => http.StreamedResponse(
  stream ?? Stream<List<int>>.value(bytes),
  status,
  headers: <String, String>{'content-type': 'video/mp4', ...headers},
  contentLength: bytes.length,
);

void main() {
  late Directory tempDir;
  late String targetPath;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('omnichat_video_fetch_');
    targetPath = '${tempDir.path}/result.mp4';
    VideoResultFetcher.debugAllowPrivateHosts = false;
  });

  tearDown(() async {
    VideoResultFetcher.debugAllowPrivateHosts = false;
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  VideoResultFetcher fetcherWith(
    _Handler handler, {
    bool allowPrivateGuard = true,
    Duration headersTimeout = const Duration(seconds: 5),
    Duration idleTimeout = const Duration(seconds: 5),
    void Function(http.Client client)? onClient,
  }) {
    return VideoResultFetcher(
      clientFactory: (cfg, token) {
        final client = _FakeClient(handler);
        onClient?.call(client);
        return client;
      },
      guard: allowPrivateGuard ? SsrfGuard(allowPrivateHosts: true) : null,
      headersTimeout: headersTimeout,
      idleTimeout: idleTimeout,
    );
  }

  test(
    'downloads same-origin video with bearer, sha256 and atomic rename',
    () async {
      final bytes = _mp4();
      String? auth;
      final active = <http.Client>{};
      final fetcher = fetcherWith((request) async {
        auth = request.headers['Authorization'];
        expect(request.followRedirects, isFalse);
        return _response(bytes);
      });
      final result = await fetcher.downloadVideo(
        url: 'https://ark.example.com/output/v.mp4',
        cfg: _cfg(),
        targetPath: targetPath,
        activeClients: active,
      );
      expect(auth, 'Bearer secret-key');
      expect(result.path, targetPath);
      expect(result.bytes, bytes.length);
      expect(result.sha256, sha256.convert(bytes).toString());
      expect(result.contentType, 'video/mp4');
      expect(await File(targetPath).readAsBytes(), bytes);
      expect(await File('$targetPath.part').exists(), isFalse);
      expect(active, isEmpty);
    },
  );

  test(
    'a cross-origin result URL never receives the provider bearer',
    () async {
      String? auth;
      final fetcher = fetcherWith((request) async {
        auth = request.headers['Authorization'];
        return _response(_mp4());
      });
      await fetcher.downloadVideo(
        url: 'https://cdn.other.example/v.mp4',
        cfg: _cfg(),
        targetPath: targetPath,
      );
      expect(auth, isNull);
    },
  );

  test('redirect across origins drops the bearer permanently', () async {
    final seen = <({Uri uri, String? auth})>[];
    final fetcher = fetcherWith((request) async {
      seen.add((uri: request.url, auth: request.headers['Authorization']));
      if (request.url.host == 'ark.example.com') {
        return _response(
          const <int>[],
          status: 302,
          headers: <String, String>{
            'location': 'https://cdn.example.com/final.mp4',
          },
        );
      }
      return _response(_mp4());
    });
    await fetcher.downloadVideo(
      url: 'https://ark.example.com/result/v.mp4',
      cfg: _cfg(),
      targetPath: targetPath,
    );
    expect(seen, hasLength(2));
    expect(seen[0].auth, 'Bearer secret-key');
    expect(seen[1].uri.toString(), 'https://cdn.example.com/final.mp4');
    expect(seen[1].auth, isNull);
  });

  test('same-origin redirect keeps the bearer', () async {
    final seen = <String?>[];
    final fetcher = fetcherWith((request) async {
      seen.add(request.headers['Authorization']);
      if (request.url.path == '/old/v.mp4') {
        return _response(
          const <int>[],
          status: 301,
          headers: const <String, String>{'location': '/new/v.mp4'},
        );
      }
      return _response(_mp4());
    });
    await fetcher.downloadVideo(
      url: 'https://ark.example.com/old/v.mp4',
      cfg: _cfg(),
      targetPath: targetPath,
    );
    expect(seen, <String?>['Bearer secret-key', 'Bearer secret-key']);
  });

  test('more than three redirects is blocked and leaves no file', () async {
    var calls = 0;
    final fetcher = fetcherWith((request) async {
      calls++;
      return _response(
        const <int>[],
        status: 302,
        headers: <String, String>{'location': '/hop$calls'},
      );
    });
    await expectLater(
      fetcher.downloadVideo(
        url: 'https://ark.example.com/start',
        cfg: _cfg(),
        targetPath: targetPath,
      ),
      throwsA(
        isA<VideoTaskException>().having(
          (e) => e.code,
          'code',
          'video_download_blocked',
        ),
      ),
    );
    expect(calls, 4);
    expect(await File(targetPath).exists(), isFalse);
    expect(await File('$targetPath.part').exists(), isFalse);
  });

  test(
    'redirect without location or to a non-http scheme is blocked',
    () async {
      final missing = fetcherWith(
        (request) async => _response(const <int>[], status: 302),
      );
      await expectLater(
        missing.downloadVideo(
          url: 'https://ark.example.com/v',
          cfg: _cfg(),
          targetPath: targetPath,
        ),
        throwsA(
          isA<VideoTaskException>().having(
            (e) => e.code,
            'code',
            'video_download_blocked',
          ),
        ),
      );

      final fileRedirect = fetcherWith(
        (request) async => _response(
          const <int>[],
          status: 302,
          headers: const <String, String>{'location': 'file:///etc/passwd'},
        ),
      );
      await expectLater(
        fileRedirect.downloadVideo(
          url: 'https://ark.example.com/v',
          cfg: _cfg(),
          targetPath: targetPath,
        ),
        throwsA(
          isA<VideoTaskException>().having(
            (e) => e.code,
            'code',
            'video_download_blocked',
          ),
        ),
      );
    },
  );

  test(
    'rejects invalid, credential-bearing and non-http result URLs',
    () async {
      var clientCalls = 0;
      final fetcher = fetcherWith((request) async {
        clientCalls++;
        return _response(_mp4());
      });
      for (final url in <String>[
        '',
        'not a url',
        'ftp://ark.example.com/v.mp4',
        'https://user:pw@ark.example.com/v.mp4',
      ]) {
        await expectLater(
          fetcher.downloadVideo(url: url, cfg: _cfg(), targetPath: targetPath),
          throwsA(
            isA<VideoTaskException>().having(
              (e) => e.code,
              'code',
              'video_download_blocked',
            ),
          ),
        );
      }
      expect(clientCalls, 0);
    },
  );

  test('default SSRF guard blocks loopback before any request', () async {
    var clientCalls = 0;
    final fetcher = fetcherWith((request) async {
      clientCalls++;
      return _response(_mp4());
    }, allowPrivateGuard: false);
    await expectLater(
      fetcher.downloadVideo(
        url: 'http://127.0.0.1:9999/v.mp4',
        cfg: _cfg(),
        targetPath: targetPath,
      ),
      throwsA(
        isA<VideoTaskException>().having(
          (e) => e.code,
          'code',
          'video_download_blocked',
        ),
      ),
    );
    expect(clientCalls, 0);
  });

  test('declared content-length over the cap rejects immediately', () async {
    var pulled = false;
    final stream = Stream<List<int>>.fromFuture(
      Future<List<int>>(() {
        pulled = true;
        return <int>[];
      }),
    );
    final fetcher = fetcherWith(
      (request) async => _response(
        const <int>[],
        headers: const <String, String>{'content-length': '101'},
        stream: stream,
      ),
    );
    await expectLater(
      fetcher.downloadVideo(
        url: 'https://ark.example.com/v.mp4',
        cfg: _cfg(),
        targetPath: targetPath,
        maxBytes: 100,
      ),
      throwsA(
        isA<VideoTaskException>().having(
          (e) => e.code,
          'code',
          'video_too_large',
        ),
      ),
    );
    expect(await File(targetPath).exists(), isFalse);
    expect(await File('$targetPath.part').exists(), isFalse);
    expect(pulled, isTrue);
  });

  test('streamed bytes over the cap abort and clean the .part file', () async {
    final chunks = <List<int>>[
      _mp4(extra: 0),
      List<int>.filled(64, 0x02),
      List<int>.filled(64, 0x03),
    ];
    final fetcher = fetcherWith(
      (request) async => http.StreamedResponse(
        Stream<List<int>>.fromIterable(chunks),
        200,
        headers: const <String, String>{'content-type': 'video/mp4'},
      ),
    );
    await expectLater(
      fetcher.downloadVideo(
        url: 'https://ark.example.com/v.mp4',
        cfg: _cfg(),
        targetPath: targetPath,
        maxBytes: 100,
      ),
      throwsA(
        isA<VideoTaskException>().having(
          (e) => e.code,
          'code',
          'video_too_large',
        ),
      ),
    );
    expect(await File('$targetPath.part').exists(), isFalse);
    expect(await File(targetPath).exists(), isFalse);
  });

  test('non-MP4 and empty bodies are rejected as unsupported_format', () async {
    for (final entry in <String, List<int>>{
      'html': utf8.encode('<html>error page</html>'),
      'empty': const <int>[],
    }.entries) {
      final fetcher = fetcherWith(
        (request) async => _response(
          entry.value,
          headers: const {'content-type': 'text/html'},
        ),
      );
      await expectLater(
        fetcher.downloadVideo(
          url: 'https://ark.example.com/v.mp4',
          cfg: _cfg(),
          targetPath: targetPath,
        ),
        throwsA(
          isA<VideoTaskException>().having(
            (e) => e.code,
            'code',
            'video_unsupported_format',
          ),
        ),
        reason: entry.key,
      );
      expect(await File(targetPath).exists(), isFalse);
      expect(await File('$targetPath.part').exists(), isFalse);
    }
  });

  test('HTTP errors map to video_provider_failed and clean up', () async {
    final fetcher = fetcherWith(
      (request) async => _response(const <int>[], status: 404),
    );
    await expectLater(
      fetcher.downloadVideo(
        url: 'https://ark.example.com/v.mp4',
        cfg: _cfg(),
        targetPath: targetPath,
      ),
      throwsA(
        isA<VideoTaskException>().having(
          (e) => e.code,
          'code',
          'video_provider_failed',
        ),
      ),
    );
    expect(await File('$targetPath.part').exists(), isFalse);
  });

  test('headers timeout maps to video_timeout', () async {
    final fetcher = fetcherWith((request) async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      return _response(_mp4());
    }, headersTimeout: const Duration(milliseconds: 30));
    await expectLater(
      fetcher.downloadVideo(
        url: 'https://ark.example.com/v.mp4',
        cfg: _cfg(),
        targetPath: targetPath,
      ),
      throwsA(
        isA<VideoTaskException>().having(
          (e) => e.code,
          'code',
          'video_timeout',
        ),
      ),
    );
  });

  test('idle stream timeout maps to video_timeout and cleans .part', () async {
    final controller = StreamController<List<int>>();
    final fetcher = fetcherWith(
      (request) async => http.StreamedResponse(controller.stream, 200),
      idleTimeout: const Duration(milliseconds: 40),
    );
    addTearDown(() async {
      if (!controller.isClosed) await controller.close();
    });
    await expectLater(
      fetcher.downloadVideo(
        url: 'https://ark.example.com/v.mp4',
        cfg: _cfg(),
        targetPath: targetPath,
      ),
      throwsA(
        isA<VideoTaskException>().having(
          (e) => e.code,
          'code',
          'video_timeout',
        ),
      ),
    );
    expect(await File('$targetPath.part').exists(), isFalse);
  });

  test('a pre-cancelled token throws StreamCancelledException', () async {
    var clientCalls = 0;
    final fetcher = fetcherWith((request) async {
      clientCalls++;
      return _response(_mp4());
    });
    final token = CancelToken()..cancel('test');
    await expectLater(
      fetcher.downloadVideo(
        url: 'https://ark.example.com/v.mp4',
        cfg: _cfg(),
        targetPath: targetPath,
        cancelToken: token,
      ),
      throwsA(isA<StreamCancelledException>()),
    );
    expect(clientCalls, 0);
  });

  test('cancelling mid-stream aborts and removes the .part file', () async {
    final controller = StreamController<List<int>>();
    final token = CancelToken();
    final fetcher = fetcherWith((request) async {
      return http.StreamedResponse(controller.stream, 200);
    });
    final future = fetcher.downloadVideo(
      url: 'https://ark.example.com/v.mp4',
      cfg: _cfg(),
      targetPath: targetPath,
      cancelToken: token,
    );
    controller.add(_mp4(extra: 0));
    await Future<void>.delayed(const Duration(milliseconds: 10));
    token.cancel('user');
    controller.add(List<int>.filled(8, 0x00));
    await controller.close();
    await expectLater(future, throwsA(isA<StreamCancelledException>()));
    expect(await File('$targetPath.part').exists(), isFalse);
    expect(await File(targetPath).exists(), isFalse);
  });

  test('poster mode validates image bytes and dimensions', () async {
    final png = _png();
    String? auth;
    final fetcher = fetcherWith((request) async {
      auth = request.headers['Authorization'];
      return _response(png, headers: const {'content-type': 'image/png'});
    });
    final posterPath = '${tempDir.path}/poster.jpg';
    final result = await fetcher.downloadPoster(
      url: 'https://ark.example.com/poster.png',
      cfg: _cfg(),
      targetPath: posterPath,
    );
    expect(auth, 'Bearer secret-key');
    expect(result.bytes, png.length);
    expect(await File(posterPath).readAsBytes(), png);

    final htmlFetcher = fetcherWith(
      (request) async => _response(utf8.encode('<html>no</html>')),
    );
    await expectLater(
      htmlFetcher.downloadPoster(
        url: 'https://ark.example.com/poster.png',
        cfg: _cfg(),
        targetPath: posterPath,
      ),
      throwsA(
        isA<VideoTaskException>().having(
          (e) => e.code,
          'code',
          'video_unsupported_format',
        ),
      ),
    );

    final tooLarge = fetcherWith(
      (request) async =>
          _response(png, headers: const {'content-length': '999999'}),
    );
    await expectLater(
      tooLarge.downloadPoster(
        url: 'https://ark.example.com/poster.png',
        cfg: _cfg(),
        targetPath: posterPath,
        maxBytes: 100,
      ),
      throwsA(
        isA<VideoTaskException>().having(
          (e) => e.code,
          'code',
          'video_too_large',
        ),
      ),
    );
  });

  test('poster redirect across origins also drops the bearer', () async {
    final seen = <String?>[];
    final fetcher = fetcherWith((request) async {
      seen.add(request.headers['Authorization']);
      if (request.url.host == 'ark.example.com') {
        return _response(
          const <int>[],
          status: 302,
          headers: const <String, String>{
            'location': 'https://cdn.example.com/p.png',
          },
        );
      }
      return _response(_png(), headers: const {'content-type': 'image/png'});
    });
    await fetcher.downloadPoster(
      url: 'https://ark.example.com/poster.png',
      cfg: _cfg(),
      targetPath: '${tempDir.path}/poster.jpg',
    );
    expect(seen, <String?>['Bearer secret-key', null]);
  });

  test('proxy config is resolved for the default client', () {
    final cfg = ProviderConfig(
      id: 'ark',
      enabled: true,
      name: 'Ark',
      apiKey: 'k',
      baseUrl: 'https://ark.example.com',
      providerType: ProviderKind.openai,
      proxyEnabled: true,
      proxyHost: 'proxy.example.com',
      proxyPort: '8080',
    );
    final proxy = VideoResultFetcher.proxyFor(cfg);
    expect(proxy, isNotNull);
    expect(proxy!.host, 'proxy.example.com');
    expect(proxy.port, 8080);
    expect(VideoResultFetcher.proxyFor(_cfg()), isNull);
  });
}
