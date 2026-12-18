// generate_image + Gemini Nano Banana: family-aware option gates, reference
// limits and result JSON.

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

ProviderConfig _google({
  Map<String, dynamic> overrides = const <String, dynamic>{},
}) => ProviderConfig(
  id: 'google',
  enabled: true,
  name: 'Google',
  apiKey: 'google-key',
  baseUrl: 'https://generativelanguage.googleapis.com/v1beta',
  providerType: ProviderKind.google,
  modelOverrides: overrides,
);

class _FakeSettings extends ChangeNotifier implements SettingsProvider {
  _FakeSettings({required this.config, required this.model});

  final ProviderConfig config;
  final String model;

  @override
  String? get imageModelProvider => config.id;

  @override
  String? get imageModelId => model;

  @override
  String? get imageModelKey => '${config.id}::$model';

  @override
  bool isWorkspaceToolEnabled(String toolName) => true;

  @override
  ProviderConfig getProviderConfig(String key, {String? defaultName}) => config;

  @override
  String get imageAspectRatio => '1:1';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Map<String, dynamic> _decode(String result) =>
    jsonDecode(result.trim().split('\n').first) as Map<String, dynamic>;

Uint8List _pngBytes({int width = 2, int height = 2}) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(10, 120, 200));
  return Uint8List.fromList(img.encodePng(image));
}

http.StreamedResponse _imageResponse(Uint8List png) {
  final body = jsonEncode(<String, dynamic>{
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
  });
  return http.StreamedResponse(
    Stream<List<int>>.value(utf8.encode(body)),
    200,
    headers: const <String, String>{'content-type': 'application/json'},
  );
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

void main() {
  late Directory tempDir;
  late PathProviderPlatform previousPathProvider;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('omnichat-gen-gemini-');
    previousPathProvider = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _FakePathProviderPlatform(tempDir.path);
    ToolImageAccessLedger.clear();
  });

  tearDown(() async {
    ToolImageAccessLedger.clear();
    PathProviderPlatform.instance = previousPathProvider;
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test('NB3 succeeds with 8K/transparent and echoes the options', () async {
    final png = _pngBytes(width: 3, height: 2);
    final fake = _FakeHttpClient((_) async => _imageResponse(png));
    final settings = _FakeSettings(
      config: _google(),
      model: 'gemini-nano-banana-3',
    );

    final result = await GenerateImageTool.execute(
      settings: settings,
      budget: ImageToolBudget(),
      args: <String, dynamic>{
        'prompt': 'a cat',
        'resolution': '8K',
        'background': 'transparent',
        'output_format': 'png',
      },
      httpClientFactory: (_) => fake,
    );

    final json = _decode(result);
    expect(json['type'], 'image_generation');
    expect(json['resolution'], '8K');
    expect(json['background'], 'transparent');
    expect(json['output_format'], 'png');
    expect(json['mime'], 'image/png');
    expect(json['width'], 3);
    expect(json['height'], 2);
    expect(fake.requests, 1);
  });

  test('NB2.1 rejects 8K before the request', () async {
    final fake = _FakeHttpClient((_) async => _imageResponse(_pngBytes()));
    final result = await GenerateImageTool.execute(
      settings: _FakeSettings(
        config: _google(),
        model: 'gemini-nano-banana-2.1',
      ),
      budget: ImageToolBudget(),
      args: <String, dynamic>{'prompt': 'a cat', 'resolution': '8K'},
      httpClientFactory: (_) => fake,
    );
    expect(_decode(result)['error'], 'option_not_supported');
    expect(fake.requests, 0);
  });

  test('transparent + jpeg is rejected', () async {
    final result = await GenerateImageTool.execute(
      settings: _FakeSettings(config: _google(), model: 'gemini-nano-banana-3'),
      budget: ImageToolBudget(),
      args: <String, dynamic>{
        'prompt': 'a cat',
        'background': 'transparent',
        'output_format': 'jpeg',
      },
      httpClientFactory: (_) =>
          _FakeHttpClient((_) async => _imageResponse(_pngBytes())),
    );
    expect(_decode(result)['error'], 'option_not_supported');
  });

  test('OpenAI models reject Gemini-only options', () async {
    final config = ProviderConfig(
      id: 'oa',
      enabled: true,
      name: 'OpenAI',
      apiKey: 'k',
      baseUrl: 'http://127.0.0.1:9/v1',
      providerType: ProviderKind.openai,
      modelOverrides: const <String, dynamic>{
        'gpt-image-1': <String, dynamic>{
          'input': <String>['text', 'image'],
          'output': <String>['image'],
        },
      },
    );
    final result = await GenerateImageTool.execute(
      settings: _FakeSettings(config: config, model: 'gpt-image-1'),
      budget: ImageToolBudget(),
      args: <String, dynamic>{'prompt': 'a cat', 'resolution': '4K'},
    );
    expect(_decode(result)['error'], 'option_not_supported');
  });

  test('Nano Banana 2 Lite caps references at four', () async {
    final result = await GenerateImageTool.execute(
      settings: _FakeSettings(
        config: _google(),
        model: 'gemini-3.1-flash-lite-image',
      ),
      budget: ImageToolBudget(),
      args: <String, dynamic>{
        'prompt': 'a cat',
        'images': List<String>.generate(5, (i) => 'missing$i.png'),
      },
      httpClientFactory: (_) =>
          _FakeHttpClient((_) async => _imageResponse(_pngBytes())),
    );
    expect(_decode(result)['error'], 'invalid_arguments');
  });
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
