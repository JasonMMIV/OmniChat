// Image result transport: data: URIs, SSRF/caps, and the same-origin bearer
// rule (a provider token must never reach a third-party result CDN).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:OmniChat/core/models/provider_oauth.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/api/chat_api_service.dart';
import 'package:OmniChat/core/services/api/image_generation_result.dart';
import 'package:OmniChat/core/services/api/image_result_fetcher.dart';
import 'package:OmniChat/core/services/api/stream_cancellation.dart';
import 'package:OmniChat/core/services/auth/provider_oauth_service.dart';
import 'package:OmniChat/core/services/web/ssrf_guard.dart';

ProviderConfig _cfg(String baseUrl) => ProviderConfig(
  id: 'fetch-test',
  enabled: true,
  name: 'fetch-test',
  apiKey: 'test-key',
  baseUrl: baseUrl,
  providerType: ProviderKind.openai,
);

String _url(HttpServer server, [String path = '/result.png']) =>
    'http://${server.address.address}:${server.port}$path';

void main() {
  test('decodes a data: URI without any network access', () async {
    final png = img.encodePng(img.Image(width: 2, height: 2));
    final fetched = await ImageResultFetcher.fetch(
      'data:image/png;base64,${base64Encode(png)}',
      cfg: _cfg('https://example.com/v1'),
    );
    expect(fetched.bytes, png);
    expect(fetched.mime, 'image/png');
  });

  test('rejects non-image data: payloads', () async {
    await expectLater(
      ImageResultFetcher.fetch(
        'data:image/svg+xml;base64,${base64Encode(utf8.encode('<svg/>'))}',
        cfg: _cfg('https://example.com/v1'),
      ),
      throwsA(
        isA<ImageToolException>().having(
          (error) => error.code,
          'code',
          'image_decode_failed',
        ),
      ),
    );
  });

  test('rejects images above the output dimension cap', () async {
    final wide = img.encodePng(img.Image(width: 8193, height: 1));
    await expectLater(
      ImageResultFetcher.fetch(
        'data:image/png;base64,${base64Encode(wide)}',
        cfg: _cfg('https://example.com/v1'),
      ),
      throwsA(
        isA<ImageToolException>().having(
          (error) => error.code,
          'code',
          'image_too_large',
        ),
      ),
    );
  });

  test(
    'downloads with no bearer to a third-party (cross-origin) host',
    () async {
      final png = img.encodePng(img.Image(width: 3, height: 2));
      final cdn = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => cdn.close(force: true));
      String? cdnAuthorization;
      cdn.listen((request) async {
        cdnAuthorization = request.headers.value(
          HttpHeaders.authorizationHeader,
        );
        request.response.statusCode = HttpStatus.ok;
        request.response.headers.contentType = ContentType('image', 'png');
        request.response.add(png);
        await request.response.close();
      });

      // A different port is a different origin.
      final provider = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => provider.close(force: true));

      final fetched = await ImageResultFetcher.fetch(
        _url(cdn),
        cfg: _cfg('${_url(provider)}/v1'),
        sameOriginBearer: 'test-key',
        guard: SsrfGuard(allowPrivateHosts: true),
      );

      expect(fetched.bytes, png);
      expect(fetched.mime, 'image/png');
      expect(cdnAuthorization, isNull);
    },
  );

  test('same-origin downloads carry the bearer', () async {
    final png = img.encodePng(img.Image(width: 2, height: 2));
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    String? authorization;
    server.listen((request) async {
      authorization = request.headers.value(HttpHeaders.authorizationHeader);
      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType = ContentType('image', 'png');
      request.response.add(png);
      await request.response.close();
    });

    await ImageResultFetcher.fetch(
      _url(server),
      cfg: _cfg('${_url(server)}/v1'),
      sameOriginBearer: 'secret-token',
      guard: SsrfGuard(allowPrivateHosts: true),
    );

    expect(authorization, 'Bearer secret-token');
  });

  test('a redirect leaving the origin drops the bearer', () async {
    final png = img.encodePng(img.Image(width: 2, height: 2));
    final cdn = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => cdn.close(force: true));
    String? cdnAuthorization;
    cdn.listen((request) async {
      cdnAuthorization = request.headers.value(HttpHeaders.authorizationHeader);
      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType = ContentType('image', 'png');
      request.response.add(png);
      await request.response.close();
    });

    final origin = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => origin.close(force: true));
    origin.listen((request) async {
      request.response.statusCode = HttpStatus.found;
      request.response.headers.set('location', _url(cdn));
      await request.response.close();
    });

    final fetched = await ImageResultFetcher.fetch(
      _url(origin, '/redirect.png'),
      cfg: _cfg('${_url(origin)}/v1'),
      sameOriginBearer: 'secret-token',
      guard: SsrfGuard(allowPrivateHosts: true),
    );

    expect(fetched.bytes, png);
    expect(cdnAuthorization, isNull);
  });

  test('the default guard refuses loopback result URLs', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      request.response.statusCode = HttpStatus.ok;
      await request.response.close();
    });

    await expectLater(
      ImageResultFetcher.fetch(_url(server), cfg: _cfg('https://x.test/v1')),
      throwsA(
        isA<ImageToolException>().having(
          (error) => error.code,
          'code',
          'image_download_blocked',
        ),
      ),
    );
  });

  test('non-image downloads fail with image_decode_failed', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType = ContentType('text', 'html');
      request.response.write('<html></html>');
      await request.response.close();
    });

    await expectLater(
      ImageResultFetcher.fetch(
        _url(server),
        cfg: _cfg('https://x.test/v1'),
        guard: SsrfGuard(allowPrivateHosts: true),
      ),
      throwsA(
        isA<ImageToolException>().having(
          (error) => error.code,
          'code',
          'image_decode_failed',
        ),
      ),
    );
  });

  test('rejects BMP bytes even when declared as image/png', () async {
    final bmp = img.encodeBmp(img.Image(width: 2, height: 2));
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType = ContentType('image', 'png');
      request.response.add(bmp);
      await request.response.close();
    });

    await expectLater(
      ImageResultFetcher.fetch(
        _url(server),
        cfg: _cfg('https://x.test/v1'),
        guard: SsrfGuard(allowPrivateHosts: true),
      ),
      throwsA(
        isA<ImageToolException>().having(
          (error) => error.code,
          'code',
          'image_decode_failed',
        ),
      ),
    );
  });

  test(
    'bearer is not reattached after a redirect chain returns home',
    () async {
      final png = img.encodePng(img.Image(width: 2, height: 2));
      String? startAuthorization;
      String? finalAuthorization;
      String? cdnAuthorization;

      final origin = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => origin.close(force: true));
      final cdn = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => cdn.close(force: true));

      origin.listen((request) async {
        if (request.uri.path == '/start') {
          startAuthorization = request.headers.value(
            HttpHeaders.authorizationHeader,
          );
          request.response.statusCode = HttpStatus.found;
          request.response.headers.set('location', _url(cdn, '/hop'));
          await request.response.close();
          return;
        }
        if (request.uri.path == '/final') {
          finalAuthorization = request.headers.value(
            HttpHeaders.authorizationHeader,
          );
          request.response.statusCode = HttpStatus.ok;
          request.response.headers.contentType = ContentType('image', 'png');
          request.response.add(png);
          await request.response.close();
        }
      });
      cdn.listen((request) async {
        cdnAuthorization = request.headers.value(
          HttpHeaders.authorizationHeader,
        );
        request.response.statusCode = HttpStatus.found;
        request.response.headers.set('location', _url(origin, '/final'));
        await request.response.close();
      });

      final fetched = await ImageResultFetcher.fetch(
        _url(origin, '/start'),
        cfg: _cfg('${_url(origin)}/v1'),
        sameOriginBearer: 'secret-token',
        guard: SsrfGuard(allowPrivateHosts: true),
      );

      expect(fetched.bytes, png);
      expect(startAuthorization, 'Bearer secret-token');
      expect(cdnAuthorization, isNull);
      expect(finalAuthorization, isNull);
    },
  );

  test('Stop cancellation aborts an in-flight download', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final started = Completer<void>();
    server.listen((request) async {
      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType = ContentType('image', 'png');
      request.response.bufferOutput = false;
      request.response.add(<int>[0x89, 0x50, 0x4e, 0x47]);
      await request.response.flush();
      if (!started.isCompleted) started.complete();
      await Future<void>.delayed(const Duration(seconds: 10));
    });

    final token = CancelToken();
    final future = ImageResultFetcher.fetch(
      _url(server),
      cfg: _cfg('https://x.test/v1'),
      guard: SsrfGuard(allowPrivateHosts: true),
      cancelToken: token,
    );
    await started.future;
    token.cancel('stop');

    await expectLater(future, throwsA(isA<StreamCancelledException>()));
  });

  test(
    'source fetch converts a remote image and validates PNG/JPEG/WebP only',
    () async {
      ImageResultFetcher.debugAllowPrivateHosts = true;
      addTearDown(() => ImageResultFetcher.debugAllowPrivateHosts = false);
      final png = img.encodePng(img.Image(width: 2, height: 2));
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        request.response.statusCode = HttpStatus.ok;
        request.response.headers.contentType = ContentType('image', 'png');
        request.response.add(png);
        await request.response.close();
      });

      final source = await ChatApiService.debugImageRefToWireSource(
        'url',
        _url(server),
        _cfg('https://api.x.ai/v1'),
      );
      expect(source.src, startsWith('data:image/png;base64,'));
      expect(source.bytes, png.length);
      expect(base64Decode(source.src.split(',').last), png);

      final bmp = img.encodeBmp(img.Image(width: 2, height: 2));
      await expectLater(
        ImageResultFetcher.fetchSource(
          'data:image/png;base64,${base64Encode(bmp)}',
          cfg: _cfg('https://api.x.ai/v1'),
        ),
        throwsA(
          isA<ImageToolException>().having(
            (error) => error.code,
            'code',
            'image_source_unsupported',
          ),
        ),
      );
    },
  );

  test(
    'OAuth same-origin download bearer resolves only for the provider origin',
    () async {
      final credentials = ProviderOAuthCredentials(
        accessToken: 'oauth-token',
        refreshToken: 'refresh-token',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
        sessionId: 'session-1',
      );
      final config = ProviderConfig.oauthAccount(
        id: 'Grok',
        name: 'Grok',
        provider: OAuthProvider.grok,
        credentials: credentials.toJson(),
      );
      final service = ProviderOAuthService.testing();

      expect(
        await ChatApiService.debugSameOriginDownloadBearer(
          config,
          'grok-imagine-image',
          'https://api.x.ai/v1/result.png',
          oauthService: service,
        ),
        'oauth-token',
      );
      expect(
        await ChatApiService.debugSameOriginDownloadBearer(
          config,
          'grok-imagine-image',
          'https://cdn.example.com/result.png',
          oauthService: service,
        ),
        isNull,
      );
    },
  );
}
