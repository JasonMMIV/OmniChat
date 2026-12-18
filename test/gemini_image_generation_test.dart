// Gemini Nano Banana image generation: family resolution, capability gates,
// generateContent bodies (Developer API vs Vertex) and response parsing.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/api/chat_api_service.dart';
import 'package:OmniChat/core/services/api/gemini_image_generation.dart';
import 'package:OmniChat/core/services/api/image_generation_result.dart';

Uint8List _pngBytes() {
  final image = img.Image(width: 2, height: 2);
  img.fill(image, color: img.ColorRgb8(12, 34, 56));
  return Uint8List.fromList(img.encodePng(image));
}

ProviderConfig _google({
  String baseUrl = 'https://generativelanguage.googleapis.com/v1beta',
  bool vertex = false,
  String? location,
  String? projectId,
  Map<String, dynamic> overrides = const <String, dynamic>{},
}) => ProviderConfig(
  id: 'GoogleImages',
  enabled: true,
  name: 'Google',
  apiKey: 'google-key',
  baseUrl: baseUrl,
  providerType: ProviderKind.google,
  vertexAI: vertex,
  location: location,
  projectId: projectId,
  modelOverrides: overrides,
);

http.Response _imageResponse(Uint8List png, {Map<String, dynamic>? extra}) {
  return http.Response(
    jsonEncode(<String, dynamic>{
      'candidates': <Map<String, dynamic>>[
        <String, dynamic>{
          'content': <String, dynamic>{
            'parts': <Map<String, dynamic>>[
              <String, dynamic>{
                'inlineData': <String, dynamic>{
                  'mimeType': 'image/png',
                  'data': base64Encode(png),
                },
              },
            ],
          },
          'finishReason': 'STOP',
        },
      ],
      ...?extra,
    }),
    200,
    headers: const <String, String>{'content-type': 'application/json'},
  );
}

void main() {
  group('family resolver', () {
    test('canonical ids', () {
      expect(
        GeminiImageGeneration.familyOf('gemini-nano-banana-3'),
        GeminiImageFamily.nanoBanana3,
      );
      expect(
        GeminiImageGeneration.familyOf('gemini-nano-banana-2.1'),
        GeminiImageFamily.nanoBanana21,
      );
      expect(
        GeminiImageGeneration.familyOf('gemini-3.1-flash-image'),
        GeminiImageFamily.nanoBanana2,
      );
      expect(
        GeminiImageGeneration.familyOf('gemini-3.1-flash-lite-image'),
        GeminiImageFamily.nanoBanana2Lite,
      );
      expect(
        GeminiImageGeneration.familyOf('gemini-3-pro-image'),
        GeminiImageFamily.nanoBananaPro,
      );
      expect(
        GeminiImageGeneration.familyOf('gemini-2.5-flash-image'),
        GeminiImageFamily.nanoBananaLegacy,
      );
    });

    test('preview, date suffixes and relay prefixes', () {
      expect(
        GeminiImageGeneration.familyOf('gemini-3-pro-image-preview'),
        GeminiImageFamily.nanoBananaPro,
      );
      expect(
        GeminiImageGeneration.familyOf('gemini-3-pro-image-preview-11-2025'),
        GeminiImageFamily.nanoBananaPro,
      );
      expect(
        GeminiImageGeneration.familyOf('models/gemini-nano-banana-3:free'),
        GeminiImageFamily.nanoBanana3,
      );
      expect(
        GeminiImageGeneration.familyOf('openrouter/google/nano-banana-3'),
        GeminiImageFamily.nanoBanana3,
      );
    });

    test('non-image ids stay unknown', () {
      expect(
        GeminiImageGeneration.familyOf('gemini-3.1-flash'),
        GeminiImageFamily.unknown,
      );
      expect(
        GeminiImageGeneration.familyOf('gpt-image-1'),
        GeminiImageFamily.unknown,
      );
      expect(GeminiImageGeneration.familyOf(null), GeminiImageFamily.unknown);
    });
  });

  group('capabilities', () {
    test('only NB3 promises 8K and transparency', () {
      final nb3 = GeminiImageGeneration.capabilitiesOf(
        GeminiImageFamily.nanoBanana3,
      );
      expect(nb3.supportsImageSize('8K'), isTrue);
      expect(nb3.supportsTransparentBackground, isTrue);
      expect(nb3.maxReferenceImages, 14);
      expect(nb3.defaultResponseModalities, <String>['IMAGE']);

      for (final family in <GeminiImageFamily>[
        GeminiImageFamily.nanoBanana21,
        GeminiImageFamily.nanoBanana2,
        GeminiImageFamily.nanoBanana2Lite,
        GeminiImageFamily.nanoBananaPro,
        GeminiImageFamily.nanoBananaLegacy,
      ]) {
        final caps = GeminiImageGeneration.capabilitiesOf(family);
        expect(caps.supportsImageSize('8K'), isFalse, reason: '$family');
        expect(caps.supportsTransparentBackground, isFalse, reason: '$family');
        expect(caps.defaultResponseModalities, contains('TEXT'));
      }
    });

    test('legacy has no resolution table and a bounded reference count', () {
      final legacy = GeminiImageGeneration.capabilitiesOf(
        GeminiImageFamily.nanoBananaLegacy,
      );
      expect(legacy.imageSizes, isEmpty);
      expect(legacy.maxReferenceImages, lessThan(14));
    });

    test('option validation rejects unsupported values', () {
      final nb3 = GeminiImageGeneration.capabilitiesOf(
        GeminiImageFamily.nanoBanana3,
      );
      final nb2 = GeminiImageGeneration.capabilitiesOf(
        GeminiImageFamily.nanoBanana2,
      );
      expect(
        () => GeminiImageGeneration.validateOptions(
          nb3,
          imageSize: '8K',
          background: 'transparent',
        ),
        returnsNormally,
      );
      expect(
        () => GeminiImageGeneration.validateOptions(nb2, imageSize: '8K'),
        throwsA(
          isA<ImageToolException>().having(
            (e) => e.code,
            'code',
            'option_not_supported',
          ),
        ),
      );
      expect(
        () => GeminiImageGeneration.validateOptions(
          nb2,
          background: 'transparent',
        ),
        throwsA(isA<ImageToolException>()),
      );
      expect(
        () => GeminiImageGeneration.validateOptions(
          nb3,
          background: 'transparent',
          outputFormat: 'jpeg',
        ),
        throwsA(isA<ImageToolException>()),
      );
      expect(
        () => GeminiImageGeneration.validateOptions(
          GeminiImageGeneration.capabilitiesOf(
            GeminiImageFamily.nanoBananaLegacy,
          ),
          imageSize: '2K',
        ),
        throwsA(isA<ImageToolException>()),
      );
    });
  });

  group('modelNameFor', () {
    test('official aliases normalise to canonical ids', () {
      final cfg = _google();
      expect(
        GeminiImageGeneration.modelNameFor(cfg, 'nano-banana-3'),
        'gemini-nano-banana-3',
      );
      expect(
        GeminiImageGeneration.modelNameFor(cfg, 'nano-banana-2'),
        'gemini-3.1-flash-image',
      );
      expect(
        GeminiImageGeneration.modelNameFor(cfg, 'nano-banana-pro'),
        'gemini-3-pro-image',
      );
    });

    test('custom relays and canonical ids are untouched', () {
      final relay = _google(baseUrl: 'https://relay.example.com/v1beta');
      expect(
        GeminiImageGeneration.modelNameFor(relay, 'nano-banana-3'),
        'nano-banana-3',
      );
      expect(
        GeminiImageGeneration.modelNameFor(_google(), 'gemini-3.1-flash-image'),
        'gemini-3.1-flash-image',
      );
    });
  });

  group('Developer API request', () {
    test('NB3 sends image config, PNG format, thinking and search', () async {
      http.Request? seen;
      final png = _pngBytes();
      final client = MockClient((request) async {
        seen = request;
        return _imageResponse(png);
      });
      final result = await GeminiImageGeneration.generate(
        client,
        _google(),
        'gemini-nano-banana-3',
        const GeminiImageRequest(
          prompt: 'a cat',
          aspectRatio: '16:9',
          imageSize: '8K',
          background: 'transparent',
          thinkingLevel: 'high',
          googleSearch: true,
        ),
      );

      final uri = seen!.url;
      expect(
        uri.path,
        endsWith('/models/gemini-nano-banana-3:generateContent'),
      );
      expect(seen!.headers['x-goog-api-key'], 'google-key');
      final body = jsonDecode(seen!.body) as Map<String, dynamic>;
      final gen = body['generationConfig'] as Map<String, dynamic>;
      expect(gen['responseModalities'], <String>['IMAGE']);
      final imageConfig = gen['imageConfig'] as Map<String, dynamic>;
      expect(imageConfig['aspectRatio'], '16:9');
      expect(imageConfig['imageSize'], '8K');
      expect(imageConfig['background'], 'TRANSPARENT');
      expect((gen['responseFormat'] as Map)['image']['mimeType'], 'IMAGE_PNG');
      expect((gen['thinkingConfig'] as Map)['thinkingLevel'], 'high');
      expect(body['tools'], isNotEmpty);
      expect(result.mime, 'image/png');
      expect(result.bytes, png);
    });

    test('NB2.1 text+image and jpeg format', () async {
      http.Request? seen;
      final client = MockClient((request) async {
        seen = request;
        return _imageResponse(_pngBytes());
      });
      await GeminiImageGeneration.generate(
        client,
        _google(),
        'gemini-nano-banana-2.1',
        const GeminiImageRequest(
          prompt: 'a dog',
          aspectRatio: '1:1',
          outputFormat: 'jpeg',
        ),
      );
      final gen =
          (jsonDecode(seen!.body) as Map)['generationConfig']
              as Map<String, dynamic>;
      expect(gen['responseModalities'], <String>['TEXT', 'IMAGE']);
      expect((gen['responseFormat'] as Map)['image']['mimeType'], 'IMAGE_JPEG');
      expect(gen.containsKey('imageConfig'), isTrue);
      expect((gen['imageConfig'] as Map).containsKey('imageSize'), isFalse);
    });

    test('model overrides merge last', () async {
      http.Request? seen;
      final client = MockClient((request) async {
        seen = request;
        return _imageResponse(_pngBytes());
      });
      await GeminiImageGeneration.generate(
        client,
        _google(
          overrides: const <String, dynamic>{
            'gemini-nano-banana-3': <String, dynamic>{
              'thinkingLevel': 'high',
              'googleSearch': true,
              'body': <Map<String, dynamic>>[
                <String, dynamic>{
                  'key': 'safetySettings',
                  'value': '[{"category":"HARM"}]',
                },
              ],
            },
          },
        ),
        'gemini-nano-banana-3',
        const GeminiImageRequest(prompt: 'x'),
      );
      final body = jsonDecode(seen!.body) as Map<String, dynamic>;
      expect(body['safetySettings'], isA<List>());
      final gen = body['generationConfig'] as Map<String, dynamic>;
      expect((gen['thinkingConfig'] as Map)['thinkingLevel'], 'high');
      expect(body['tools'], isNotEmpty);
    });
  });

  group('Vertex request', () {
    test('NB3 global uses imageOutputOptions', () async {
      http.Request? seen;
      final client = MockClient((request) async {
        seen = request;
        return _imageResponse(_pngBytes());
      });
      await GeminiImageGeneration.generate(
        client,
        _google(vertex: true, location: 'global', projectId: 'demo-project'),
        'gemini-nano-banana-3',
        const GeminiImageRequest(prompt: 'x', outputFormat: 'jpeg'),
      );
      expect(seen!.url.host, 'aiplatform.googleapis.com');
      expect(
        seen!.url.path,
        contains(
          '/projects/demo-project/locations/global/publishers/google/models/'
          'gemini-nano-banana-3:generateContent',
        ),
      );
      expect(seen!.headers['Authorization'], isNotNull);
      final gen =
          (jsonDecode(seen!.body) as Map)['generationConfig']
              as Map<String, dynamic>;
      expect(gen.containsKey('responseFormat'), isFalse);
      final imageConfig = gen['imageConfig'] as Map<String, dynamic>;
      expect(
        (imageConfig['imageOutputOptions'] as Map)['mimeType'],
        'image/jpeg',
      );
    });

    test('NB3 outside global is rejected before the request', () async {
      var called = false;
      final client = MockClient((_) async {
        called = true;
        return _imageResponse(_pngBytes());
      });
      await expectLater(
        GeminiImageGeneration.generate(
          client,
          _google(
            vertex: true,
            location: 'us-central1',
            projectId: 'demo-project',
          ),
          'gemini-nano-banana-3',
          const GeminiImageRequest(prompt: 'x'),
        ),
        throwsA(
          isA<ImageToolException>().having(
            (e) => e.code,
            'code',
            'vertex_region_not_supported',
          ),
        ),
      );
      expect(called, isFalse);
    });
  });

  group('response parsing', () {
    test('skips thought parts', () async {
      final png = _pngBytes();
      final client = MockClient((_) async {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'candidates': <Map<String, dynamic>>[
              <String, dynamic>{
                'content': <String, dynamic>{
                  'parts': <Map<String, dynamic>>[
                    <String, dynamic>{
                      'thought': true,
                      'inlineData': <String, dynamic>{
                        'mimeType': 'image/png',
                        'data': base64Encode(<int>[1, 2, 3]),
                      },
                    },
                    <String, dynamic>{
                      'inlineData': <String, dynamic>{
                        'mimeType': 'image/png',
                        'data': base64Encode(png),
                      },
                    },
                  ],
                },
              },
            ],
          }),
          200,
        );
      });
      final result = await GeminiImageGeneration.generate(
        client,
        _google(),
        'gemini-nano-banana-3',
        const GeminiImageRequest(prompt: 'x'),
      );
      expect(result.bytes, png);
    });

    test('blocked prompt is image_blocked', () async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode(<String, dynamic>{
            'promptFeedback': <String, dynamic>{'blockReason': 'IMAGE_SAFETY'},
            'candidates': <dynamic>[],
          }),
          200,
        ),
      );
      await expectLater(
        GeminiImageGeneration.generate(
          client,
          _google(),
          'gemini-nano-banana-2.1',
          const GeminiImageRequest(prompt: 'x'),
        ),
        throwsA(
          isA<ImageToolException>().having(
            (e) => e.code,
            'code',
            'image_blocked',
          ),
        ),
      );
    });

    test(
      'non-2xx is image_generation_failed without leaking the key',
      () async {
        final client = MockClient((_) async => http.Response('bad', 400));
        try {
          await GeminiImageGeneration.generate(
            client,
            _google(),
            'gemini-nano-banana-3',
            const GeminiImageRequest(prompt: 'x'),
          );
          fail('expected failure');
        } catch (e) {
          expect(e, isA<ImageToolException>());
          expect(e.toString(), isNot(contains('google-key')));
        }
      },
    );

    test('unknown family is rejected before any request', () async {
      var called = false;
      final client = MockClient((_) async {
        called = true;
        return _imageResponse(_pngBytes());
      });
      await expectLater(
        GeminiImageGeneration.generate(
          client,
          _google(),
          'gemini-3.1-flash',
          const GeminiImageRequest(prompt: 'x'),
        ),
        throwsA(
          isA<ImageToolException>().having(
            (e) => e.code,
            'code',
            'image_model_unavailable',
          ),
        ),
      );
      expect(called, isFalse);
    });
  });

  group('ChatApiService integration', () {
    test('isToolImageModel accepts a Gemini family', () {
      final cfg = _google();
      expect(
        ChatApiService.isToolImageModel(cfg, 'gemini-nano-banana-3'),
        isTrue,
      );
      expect(ChatApiService.isToolImageModel(cfg, 'gemini-3.1-flash'), isFalse);
      // A custom Google relay still speaks `generateContent`.
      expect(
        ChatApiService.isToolImageModel(
          _google(baseUrl: 'https://relay.example.com/v1'),
          'gemini-nano-banana-3',
        ),
        isTrue,
      );
    });

    test(
      'generateImageForTool routes Gemini edits through generateContent',
      () async {
        final png = _pngBytes();
        final dir = await Directory.systemTemp.createTemp('omnichat-gemini-');
        addTearDown(() async {
          if (await dir.exists()) await dir.delete(recursive: true);
        });
        final source = File('${dir.path}/source.png');
        await source.writeAsBytes(png, flush: true);

        http.Request? seen;
        final client = MockClient((request) async {
          seen = request;
          return _imageResponse(png);
        });
        final payload = await ChatApiService.generateImageForTool(
          client,
          _google(),
          'gemini-nano-banana-3',
          'edit it',
          imagePaths: <String>[source.path],
          imageSize: '2K',
          background: 'transparent',
          outputFormat: 'png',
        );
        expect(seen!.url.path, contains(':generateContent'));
        final body = jsonDecode(seen!.body) as Map<String, dynamic>;
        final parts = ((body['contents'] as List).first['parts']) as List;
        expect(parts.length, 2);
        expect((parts[1] as Map)['inline_data']['data'], base64Encode(png));
        final gen = body['generationConfig'] as Map<String, dynamic>;
        expect((gen['imageConfig'] as Map)['imageSize'], '2K');
        expect((gen['imageConfig'] as Map)['background'], 'TRANSPARENT');
        expect(payload.mime, 'image/png');
        expect(payload.providerModelId, 'gemini-nano-banana-3');
      },
    );

    test('too many reference images returns invalid_arguments', () async {
      final png = _pngBytes();
      final dir = await Directory.systemTemp.createTemp('omnichat-gemini-');
      addTearDown(() async {
        if (await dir.exists()) await dir.delete(recursive: true);
      });
      final paths = <String>[];
      for (var i = 0; i < 15; i++) {
        final file = File('${dir.path}/s$i.png');
        await file.writeAsBytes(png, flush: true);
        paths.add(file.path);
      }
      await expectLater(
        ChatApiService.generateImageForTool(
          MockClient((_) async => _imageResponse(png)),
          _google(),
          'gemini-nano-banana-3',
          'x',
          imagePaths: paths,
        ),
        throwsA(
          isA<ImageToolException>().having(
            (e) => e.code,
            'code',
            'invalid_arguments',
          ),
        ),
      );
    });

    test('legacy family that cannot edit refuses source images', () async {
      final png = _pngBytes();
      final dir = await Directory.systemTemp.createTemp('omnichat-gemini-');
      addTearDown(() async {
        if (await dir.exists()) await dir.delete(recursive: true);
      });
      final source = File('${dir.path}/source.png');
      await source.writeAsBytes(png, flush: true);
      final cfg = _google(
        overrides: const <String, dynamic>{
          'gemini-2.5-flash-image': <String, dynamic>{
            'input': <String>['text'],
            'output': <String>['image'],
          },
        },
      );
      await expectLater(
        ChatApiService.generateImageForTool(
          MockClient((_) async => _imageResponse(png)),
          cfg,
          'gemini-2.5-flash-image',
          'x',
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
  });
}
