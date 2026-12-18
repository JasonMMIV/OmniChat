import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/file/tool_image_access_ledger.dart';
import 'package:OmniChat/core/services/tools/generate_image_tool.dart';
import 'package:OmniChat/core/services/tools/image_tool_budget.dart';

ProviderConfig _cfg(String id, {Map<String, dynamic> overrides = const {}}) =>
    ProviderConfig(
      id: id,
      enabled: true,
      name: id,
      apiKey: 'test-key',
      baseUrl: 'http://127.0.0.1:9/v1',
      providerType: ProviderKind.openai,
      modelOverrides: overrides,
    );

const Map<String, dynamic> _imageOutputOnly = {
  'gpt-image-1': {
    'input': ['text'],
    'output': ['image'],
  },
};

const Map<String, dynamic> _imageEditModel = {
  'gpt-image-1': {
    'input': ['text', 'image'],
    'output': ['image'],
  },
};

class _FakeSettings extends ChangeNotifier implements SettingsProvider {
  _FakeSettings({
    this.imageProvider,
    this.imageModel,
    Map<String, ProviderConfig>? configs,
    this.toolsEnabled = true,
  }) : _configs = configs ?? <String, ProviderConfig>{};

  final Map<String, ProviderConfig> _configs;
  final String? imageProvider;
  final String? imageModel;
  final bool toolsEnabled;

  @override
  String? get imageModelProvider => imageProvider;

  @override
  String? get imageModelId => imageModel;

  @override
  String? get imageModelKey => (imageProvider != null && imageModel != null)
      ? '$imageProvider::$imageModel'
      : null;

  @override
  bool isWorkspaceToolEnabled(String toolName) => toolsEnabled;

  @override
  ProviderConfig getProviderConfig(String key, {String? defaultName}) =>
      _configs[key]!;

  @override
  String get imageAspectRatio => '1:1';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Map<String, dynamic> _decode(String result) =>
    jsonDecode(result.trim().split('\n').first) as Map<String, dynamic>;

void main() {
  group('schema', () {
    test('declares prompt, optional images and aspect_ratio', () {
      final def = GenerateImageTool.definition();
      final fn = def['function'] as Map<String, dynamic>;
      expect(fn['name'], 'generate_image');
      expect(
        (fn['description'] ?? '').toString(),
        contains('not automatically attached'),
      );
      final params = fn['parameters'] as Map<String, dynamic>;
      expect(params['required'], <String>['prompt']);
      expect(params['additionalProperties'], isFalse);
      final props = params['properties'] as Map<String, dynamic>;
      expect(props.containsKey('prompt'), isTrue);
      expect(props.containsKey('images'), isTrue);
      expect(
        (props['images'] as Map<String, dynamic>)['maxItems'],
        GenerateImageTool.maxReferenceImages,
      );
      expect(props.containsKey('resolution'), isTrue);
      expect(props.containsKey('background'), isTrue);
      expect(props.containsKey('output_format'), isTrue);
      expect(props.containsKey('aspect_ratio'), isTrue);
      expect(props.containsKey('image'), isFalse);
    });
  });

  group('shouldAdvertise', () {
    test('true without an image model (the card offers Select model)', () {
      final settings = _FakeSettings(configs: {'oa': _cfg('oa')});
      expect(
        GenerateImageTool.shouldAdvertise(
          settings: settings,
          chatProviderKey: 'oa',
          chatModelId: 'gpt-4o',
        ),
        isTrue,
      );
    });

    test('false when the Add-ons switch is off', () {
      final settings = _FakeSettings(
        configs: {'oa': _cfg('oa')},
        toolsEnabled: false,
      );
      expect(
        GenerateImageTool.shouldAdvertise(
          settings: settings,
          chatProviderKey: 'oa',
          chatModelId: 'gpt-4o',
        ),
        isFalse,
      );
    });

    test('false for an image-output chat model routed to the Images API', () {
      final settings = _FakeSettings(configs: {'oa': _cfg('oa')});
      expect(
        GenerateImageTool.shouldAdvertise(
          settings: settings,
          chatProviderKey: 'oa',
          chatModelId: 'gpt-image-1',
        ),
        isFalse,
      );
    });

    test('false when the chat provider is unknown (fail closed)', () {
      final settings = _FakeSettings(configs: {'oa': _cfg('oa')});
      expect(
        GenerateImageTool.shouldAdvertise(
          settings: settings,
          chatProviderKey: 'missing',
          chatModelId: 'gpt-4o',
        ),
        isFalse,
      );
    });
  });

  group('execute', () {
    test('no image model returns an actionable Select model error', () async {
      final settings = _FakeSettings(configs: {'oa': _cfg('oa')});
      final result = await GenerateImageTool.execute(
        settings: settings,
        budget: ImageToolBudget(),
        args: <String, dynamic>{'prompt': 'a cat'},
      );
      final json = _decode(result);
      expect(json['error'], 'image_model_not_configured');
      expect(json['requires_user_action'], 'select_image_model');
      expect(
        (json['action'] as Map<String, dynamic>)['filter'],
        'image_generation',
      );
    });

    test(
      'a text-only image model reports image_model_not_image_output',
      () async {
        final settings = _FakeSettings(
          imageProvider: 'oa',
          imageModel: 'plain-text',
          configs: {
            'oa': _cfg(
              'oa',
              overrides: const {
                'plain-text': {
                  'input': ['text'],
                  'output': ['text'],
                },
              },
            ),
          },
        );
        final result = await GenerateImageTool.execute(
          settings: settings,
          budget: ImageToolBudget(),
          args: <String, dynamic>{'prompt': 'a cat'},
        );
        expect(_decode(result)['error'], 'image_model_not_image_output');
      },
    );

    test('source images on a text-to-image-only model are refused', () async {
      final settings = _FakeSettings(
        imageProvider: 'oa',
        imageModel: 'gpt-image-1',
        configs: {'oa': _cfg('oa', overrides: _imageOutputOnly)},
      );
      final result = await GenerateImageTool.execute(
        settings: settings,
        budget: ImageToolBudget(),
        args: <String, dynamic>{
          'prompt': 'repaint',
          'images': <String>['/tmp/does-not-matter.png'],
        },
      );
      final json = _decode(result);
      expect(json['error'], 'image_to_image_not_supported');
      expect((json['action'] as Map<String, dynamic>)['filter'], 'image_edit');
    });

    test('rejects invalid arguments without touching the provider', () async {
      final settings = _FakeSettings(
        imageProvider: 'oa',
        imageModel: 'gpt-image-1',
        configs: {'oa': _cfg('oa', overrides: _imageEditModel)},
      );
      for (final args in <Map<String, dynamic>>[
        <String, dynamic>{'prompt': '   '},
        <String, dynamic>{'prompt': 'ok', 'image': 'a.png'},
        <String, dynamic>{'prompt': 'ok', 'aspect_ratio': '5:7'},
        <String, dynamic>{
          'prompt': 'ok',
          'images': List<String>.generate(15, (i) => 'image$i.png'),
        },
        <String, dynamic>{'prompt': 'ok', 'resolution': '16K'},
        <String, dynamic>{'prompt': 'ok', 'background': 'checkerboard'},
        <String, dynamic>{'prompt': 'ok', 'output_format': 'gif'},
      ]) {
        final result = await GenerateImageTool.execute(
          settings: settings,
          budget: ImageToolBudget(),
          args: args,
        );
        expect(_decode(result)['error'], 'invalid_arguments', reason: '$args');
      }
    });
  });

  group('budget', () {
    test('caps successes at 4 and attempts at 8', () {
      final budget = ImageToolBudget();
      for (var i = 0; i < 4; i++) {
        budget.reserveAttempt();
        budget.completeSuccess();
      }
      expect(budget.canStart, isFalse);
      expect(budget.reserveAttempt, throwsA(isA<ImageBudgetExceeded>()));

      final failing = ImageToolBudget();
      for (var i = 0; i < 8; i++) {
        failing.reserveAttempt();
        failing.completeFailure();
      }
      expect(failing.canStart, isFalse);
      expect(failing.reserveAttempt, throwsA(isA<ImageBudgetExceeded>()));
    });
  });

  group('execute with a mocked HTTP client', () {
    late Directory tempDir;
    late PathProviderPlatform previousPathProvider;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('omnichat-gen-tool-');
      previousPathProvider = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _FakePathProviderPlatform(tempDir.path);
      ToolImageAccessLedger.clear();
    });

    tearDown(() async {
      ToolImageAccessLedger.clear();
      PathProviderPlatform.instance = previousPathProvider;
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    _FakeSettings imageSettings() => _FakeSettings(
      imageProvider: 'oa',
      imageModel: 'gpt-image-1',
      configs: {'oa': _cfg('oa', overrides: _imageEditModel)},
    );

    test('text-to-image saves, trusts and returns the image', () async {
      final png = _pngBytes(width: 3, height: 2);
      final fake = _FakeHttpClient(
        (request) async => _jsonResponse({
          'data': [
            {'b64_json': base64Encode(png)},
          ],
        }),
      );
      final budget = ImageToolBudget();
      String? persistedPath;
      String? persistedSha;
      String? persistedContent;

      final result = await GenerateImageTool.execute(
        settings: imageSettings(),
        budget: budget,
        args: <String, dynamic>{'prompt': 'a cat', 'aspect_ratio': '1:1'},
        httpClientFactory: (_) => fake,
        persistImagePreview:
            ({
              required String content,
              required String imagePath,
              String? imageSha256,
            }) async {
              persistedContent = content;
              persistedPath = imagePath;
              persistedSha = imageSha256;
            },
      );

      final json = _decode(result);
      expect(json['type'], 'image_generation');
      expect(json['mode'], 'text_to_image');
      expect(json['mime'], 'image/png');
      expect(json['width'], 3);
      expect(json['height'], 2);
      expect(json['model'], 'gpt-image-1');
      expect(json['note'].toString(), contains('not attached'));
      expect(json['note'].toString(), contains('file_view_image'));
      final path = json['path'] as String;
      expect(path, contains('gen_'));
      expect(File(path).existsSync(), isTrue);
      expect(result.split('\n').last, '[image:$path]');
      expect(budget.successes, 1);
      expect(ToolImageAccessLedger.contains(path), isTrue);
      expect(persistedPath, path);
      expect(persistedContent, result);
      expect(persistedSha, isNotNull);
      expect(fake.requests, 1);
    });

    test('the client factory receives the image provider config', () async {
      ProviderConfig? received;
      final fake = _FakeHttpClient(
        (request) async => _jsonResponse({
          'data': [
            {'b64_json': base64Encode(_pngBytes())},
          ],
        }),
      );

      final result = await GenerateImageTool.execute(
        settings: imageSettings(),
        budget: ImageToolBudget(),
        args: <String, dynamic>{'prompt': 'a cat'},
        httpClientFactory: (config) {
          received = config;
          return fake;
        },
      );

      expect(_decode(result)['type'], 'image_generation');
      expect(received?.id, 'oa');
    });

    test('a provider failure maps once and is never retried', () async {
      final fake = _FakeHttpClient(
        (request) async => _jsonResponse({
          'error': {'message': 'rate limited'},
        }, status: 429),
      );
      final budget = ImageToolBudget();

      final result = await GenerateImageTool.execute(
        settings: imageSettings(),
        budget: budget,
        args: <String, dynamic>{'prompt': 'a cat'},
        httpClientFactory: (_) => fake,
      );

      expect(_decode(result)['error'], 'image_generation_failed');
      expect(fake.requests, 1, reason: 'P0 never retries inside the tool');
      expect(budget.successes, 0);
      expect(budget.attempts, 1);
    });

    test('rejects BMP base64 response even with image/png MIME', () async {
      final bmp = img.encodeBmp(img.Image(width: 2, height: 2));
      final fake = _FakeHttpClient(
        (request) async => _jsonResponse({
          'data': [
            {'b64_json': base64Encode(bmp), 'media_type': 'image/png'},
          ],
        }),
      );
      final budget = ImageToolBudget();

      final result = await GenerateImageTool.execute(
        settings: imageSettings(),
        budget: budget,
        args: <String, dynamic>{'prompt': 'a cat'},
        httpClientFactory: (_) => fake,
      );

      expect(_decode(result)['error'], 'image_decode_failed');
      expect(budget.successes, 0);
      expect(ToolImageAccessLedger.snapshot(), isEmpty);
    });

    test('Stop after provider response prevents save and success', () async {
      final active = <http.Client>{};
      final fake = _FakeHttpClient((request) async {
        // Simulate Stop racing the response: active set is cleared/closed.
        active.clear();
        return _jsonResponse({
          'data': [
            {'b64_json': base64Encode(_pngBytes())},
          ],
        });
      });
      final budget = ImageToolBudget();

      final result = await GenerateImageTool.execute(
        settings: imageSettings(),
        budget: budget,
        args: <String, dynamic>{'prompt': 'a cat'},
        activeClients: active,
        httpClientFactory: (_) => fake,
      );

      expect(_decode(result)['error'], 'cancelled');
      expect(budget.successes, 0);
      expect(budget.inFlight, 0);
      expect(ToolImageAccessLedger.snapshot(), isEmpty);
    });

    test(
      'Stop (client removed from the active set) reports cancelled',
      () async {
        final active = <http.Client>{};
        var registeredAtSend = false;
        final fake = _FakeHttpClient((request) async {
          // cancelActiveImageGenerations() clears the set, then closes clients.
          registeredAtSend = active.isNotEmpty;
          active.clear();
          throw http.ClientException('Client is already closed');
        });
        final budget = ImageToolBudget();

        final result = await GenerateImageTool.execute(
          settings: imageSettings(),
          budget: budget,
          args: <String, dynamic>{'prompt': 'a cat'},
          activeClients: active,
          httpClientFactory: (_) => fake,
        );

        expect(_decode(result)['error'], 'cancelled');
        expect(budget.successes, 0);
        expect(
          registeredAtSend,
          isTrue,
          reason: 'the tool must register its client before the request',
        );
      },
    );

    test(
      'a failure with the client still registered is not cancelled',
      () async {
        final active = <http.Client>{};
        final fake = _FakeHttpClient(
          (request) async => _jsonResponse({
            'error': {'message': 'boom'},
          }, status: 500),
        );

        final result = await GenerateImageTool.execute(
          settings: imageSettings(),
          budget: ImageToolBudget(),
          args: <String, dynamic>{'prompt': 'a cat'},
          activeClients: active,
          httpClientFactory: (_) => fake,
        );

        expect(_decode(result)['error'], 'image_generation_failed');
      },
    );
  });
}

class _FakeHttpClient extends http.BaseClient {
  _FakeHttpClient(this._respond);

  final Future<http.StreamedResponse> Function(http.BaseRequest request)
  _respond;
  int requests = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    requests++;
    return _respond(request);
  }
}

http.StreamedResponse _jsonResponse(
  Map<String, dynamic> body, {
  int status = 200,
}) {
  final bytes = utf8.encode(jsonEncode(body));
  return http.StreamedResponse(
    Stream<List<int>>.value(bytes),
    status,
    headers: const <String, String>{'content-type': 'application/json'},
  );
}

Uint8List _pngBytes({int width = 2, int height = 2}) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(30, 160, 90));
  return Uint8List.fromList(img.encodePng(image));
}

class _FakePathProviderPlatform extends PathProviderPlatform {
  _FakePathProviderPlatform(this.path);

  final String path;

  @override
  Future<String?> getApplicationDocumentsPath() async => path;

  @override
  Future<String?> getApplicationSupportPath() async => path;

  @override
  Future<String?> getApplicationCachePath() async => '$path/cache';

  @override
  Future<String?> getTemporaryPath() async => '$path/tmp';
}
