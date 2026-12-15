// ChatApiService.generateImageForTool: the structured entry point the local
// `generate_image` tool calls. Covers the b64 / edits / Agnes-limit / SSRF
// behaviours without the chat pipeline (pattern mirrors
// openai_images_api_test.dart's local HttpServer fixtures).

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/api/chat_api_service.dart';
import 'package:OmniChat/core/services/api/image_generation_result.dart';

const Map<String, dynamic> _imageOutput = {
  'gpt-image-1': {
    'input': ['text'],
    'output': ['image'],
  },
};

const Map<String, dynamic> _imageEdit = {
  'gpt-image-1': {
    'input': ['text', 'image'],
    'output': ['image'],
  },
};

ProviderConfig _cfg(
  String baseUrl, {
  Map<String, dynamic> overrides = _imageOutput,
}) {
  return ProviderConfig(
    id: 'ImgApiTest',
    enabled: true,
    name: 'ImgApiTest',
    apiKey: 'test-key',
    baseUrl: baseUrl,
    providerType: ProviderKind.openai,
    modelOverrides: overrides,
  );
}

String _baseUrl(HttpServer server) =>
    'http://${server.address.address}:${server.port}/v1';

Uint8List _pngBytes() {
  final image = img.Image(width: 2, height: 2);
  img.fill(image, color: img.ColorRgb8(80, 40, 200));
  return Uint8List.fromList(img.encodePng(image));
}

Future<HttpServer> _serve(
  void Function(HttpRequest request, String rawBody) handler,
) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    // A JSON response body is UTF-8; a multipart edit body carries raw image
    // bytes, so decode leniently for the assertions.
    final bytes = <int>[];
    await for (final chunk in request) {
      bytes.addAll(chunk);
    }
    handler(request, utf8.decode(bytes, allowMalformed: true));
  });
  return server;
}

void _writeJson(HttpRequest request, Map<String, dynamic> body) {
  request.response.statusCode = HttpStatus.ok;
  request.response.headers.contentType = ContentType.json;
  request.response.write(jsonEncode(body));
  request.response.close();
}

void main() {
  test('text-to-image decodes b64 into bytes and a MIME', () async {
    final png = _pngBytes();
    late String receivedPath;
    final server = await _serve((request, _) {
      receivedPath = request.uri.path;
      _writeJson(request, {
        'data': [
          {'b64_json': base64Encode(png)},
        ],
      });
    });
    addTearDown(() => server.close(force: true));

    final client = http.Client();
    addTearDown(client.close);
    final payload = await ChatApiService.generateImageForTool(
      client,
      _cfg(_baseUrl(server)),
      'gpt-image-1',
      'a cat',
      aspectRatio: '1:1',
    );

    expect(receivedPath, endsWith('/images/generations'));
    expect(payload.bytes, png);
    expect(payload.mime, 'image/png');
  });

  test('useImagesApi=false is refused before any request', () async {
    final cfg = _cfg(
      'http://127.0.0.1:9/v1',
      overrides: const {
        'gpt-image-1': {
          'input': ['text', 'image'],
          'output': ['image'],
          'useImagesApi': false,
        },
      },
    );
    await expectLater(
      ChatApiService.generateImageForTool(
        http.Client(),
        cfg,
        'gpt-image-1',
        'a cat',
      ),
      throwsA(
        isA<ImageToolException>().having(
          (e) => e.code,
          'code',
          'image_api_disabled',
        ),
      ),
    );
  });

  test('a text model cannot generate images', () async {
    await expectLater(
      ChatApiService.generateImageForTool(
        http.Client(),
        _cfg('http://127.0.0.1:9/v1'),
        'gpt-4o',
        'a cat',
      ),
      throwsA(
        isA<ImageToolException>().having(
          (e) => e.code,
          'code',
          'image_model_not_image_output',
        ),
      ),
    );
  });

  test('an edit sends the source image to /images/edits', () async {
    final png = _pngBytes();
    final dir = await Directory.systemTemp.createTemp('omnichat-api-edit-');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    final source = File('${dir.path}/source.png');
    await source.writeAsBytes(png, flush: true);

    late String receivedPath;
    late String receivedContentType;
    late String receivedRaw;
    final server = await _serve((request, raw) {
      receivedPath = request.uri.path;
      receivedContentType = request.headers.contentType?.mimeType ?? '';
      receivedRaw = raw;
      _writeJson(request, {
        'data': [
          {'b64_json': base64Encode(png)},
        ],
      });
    });
    addTearDown(() => server.close(force: true));

    final client = http.Client();
    addTearDown(client.close);
    final payload = await ChatApiService.generateImageForTool(
      client,
      _cfg(_baseUrl(server), overrides: _imageEdit),
      'gpt-image-1',
      'repaint it',
      imagePaths: <String>[source.path],
      aspectRatio: 'auto',
    );

    expect(receivedPath, endsWith('/images/edits'));
    expect(receivedContentType, 'multipart/form-data');
    expect(receivedRaw, contains('name="image'));
    expect(payload.mime, 'image/png');
  });

  test('an edit on a text-to-image-only model is refused', () async {
    final dir = await Directory.systemTemp.createTemp('omnichat-api-edit-');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    final source = File('${dir.path}/source.png');
    await source.writeAsBytes(_pngBytes(), flush: true);

    await expectLater(
      ChatApiService.generateImageForTool(
        http.Client(),
        _cfg('http://127.0.0.1:9/v1'),
        'gpt-image-1',
        'repaint it',
        imagePaths: <String>[source.path],
      ),
      throwsA(
        isA<ImageToolException>().having(
          (e) => e.code,
          'code',
          'image_to_image_not_supported',
        ),
      ),
    );
  });

  test('a returned URL pointing at loopback is blocked by SsrfGuard', () async {
    final server = await _serve((request, _) {
      _writeJson(request, {
        'data': [
          {
            'url':
                'http://127.0.0.1:${request.connectionInfo?.localPort ?? 0}/x.png',
          },
        ],
      });
    });
    addTearDown(() => server.close(force: true));

    final client = http.Client();
    addTearDown(client.close);
    await expectLater(
      ChatApiService.generateImageForTool(
        client,
        _cfg(_baseUrl(server)),
        'gpt-image-1',
        'a cat',
      ),
      throwsA(
        isA<ImageToolException>().having(
          (e) => e.code,
          'code',
          'image_download_blocked',
        ),
      ),
    );
  });

  test('invalid base64 is an image_decode_failed', () async {
    final server = await _serve((request, _) {
      _writeJson(request, {
        'data': [
          {'b64_json': 'not valid base64'},
        ],
      });
    });
    addTearDown(() => server.close(force: true));

    final client = http.Client();
    addTearDown(client.close);
    await expectLater(
      ChatApiService.generateImageForTool(
        client,
        _cfg(_baseUrl(server)),
        'gpt-image-1',
        'a cat',
      ),
      throwsA(
        isA<ImageToolException>().having(
          (e) => e.code,
          'code',
          'image_decode_failed',
        ),
      ),
    );
  });

  group('ensureAgnesSourceLimits', () {
    test('accepts small sources', () {
      ChatApiService.ensureAgnesSourceLimits(<int>[
        1 * 1024 * 1024,
        2 * 1024 * 1024,
      ]);
    });

    test('rejects a single source above 10 MB', () {
      expect(
        () => ChatApiService.ensureAgnesSourceLimits(<int>[
          ChatApiService.agnesSourceMaxSingleBytes + 1,
        ]),
        throwsA(
          isA<ImageToolException>().having(
            (e) => e.code,
            'code',
            'image_source_too_large',
          ),
        ),
      );
    });

    test('rejects a combined payload above 20 MB', () {
      final eightMb = 8 * 1024 * 1024;
      expect(
        () => ChatApiService.ensureAgnesSourceLimits(<int>[
          eightMb,
          eightMb,
          eightMb,
        ]),
        throwsA(
          isA<ImageToolException>().having(
            (e) => e.code,
            'code',
            'image_source_too_large',
          ),
        ),
      );
    });
  });
}
