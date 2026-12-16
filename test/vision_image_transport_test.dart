// Wire-shape tests for the unified vision image pipeline. Each test captures
// the real request body from ChatApiService.sendMessageStream so the planner →
// codec → transport contract is exercised end to end.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/api/chat_api_service.dart';
import 'package:OmniChat/core/services/api/vision_image_codec.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

class _CaptureServer {
  late HttpServer server;
  late String baseUrl;
  final List<Map<String, dynamic>> bodies = <Map<String, dynamic>>[];
  final List<Uint8List> rawBodies = <Uint8List>[];
  final List<String> paths = <String>[];
  final List<String> methods = <String>[];

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://127.0.0.1:${server.port}';
    server.listen(_handle);
  }

  Future<void> stop() async {
    await server.close(force: true);
  }

  void clear() {
    bodies.clear();
    rawBodies.clear();
    paths.clear();
    methods.clear();
  }

  Future<void> _handle(HttpRequest req) async {
    methods.add(req.method);
    paths.add(req.uri.path);
    if (req.method == 'HEAD') {
      req.response.statusCode = 200;
      await req.response.close();
      return;
    }
    final chunks = <int>[];
    await for (final chunk in req) {
      chunks.addAll(chunk);
    }
    final bytes = Uint8List.fromList(chunks);
    final raw = utf8.decode(bytes, allowMalformed: true);
    Map<String, dynamic>? json;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) json = decoded.cast<String, dynamic>();
    } catch (_) {}
    if (json != null) {
      bodies.add(json);
    } else {
      rawBodies.add(bytes);
    }

    req.response.headers.contentType = ContentType.json;
    if (req.uri.path.contains('/images/edits') ||
        req.uri.path.contains('/images/generations')) {
      req.response.write(
        jsonEncode({
          'data': [
            {'url': 'https://example.com/generated.png'},
          ],
        }),
      );
    } else if (req.uri.path.contains('streamGenerateContent')) {
      req.response.headers.contentType = ContentType('text', 'event-stream');
      req.response.write(
        'data: ${jsonEncode({
          'candidates': [
            {
              'content': {
                'role': 'model',
                'parts': [
                  {'text': 'ok'},
                ],
              },
              'finishReason': 'STOP',
            },
          ],
          'usageMetadata': {'promptTokenCount': 5, 'candidatesTokenCount': 5, 'totalTokenCount': 10},
        })}\n\n',
      );
    } else if (req.uri.path.contains('generateContent')) {
      req.response.write(
        jsonEncode({
          'candidates': [
            {
              'content': {
                'role': 'model',
                'parts': [
                  {'text': 'ok'},
                ],
              },
              'finishReason': 'STOP',
            },
          ],
        }),
      );
    } else if (req.uri.path.contains('/messages')) {
      req.response.write(
        jsonEncode({
          'content': [
            {'type': 'text', 'text': 'ok'},
          ],
          'stop_reason': 'end_turn',
          'usage': {'input_tokens': 5, 'output_tokens': 5},
        }),
      );
    } else if (req.uri.path.contains('/responses')) {
      req.response.write(
        jsonEncode({
          'id': 'resp_1',
          'output': [
            {'type': 'output_text', 'text': 'ok'},
          ],
          'usage': {'input_tokens': 5, 'output_tokens': 5, 'total_tokens': 10},
        }),
      );
    } else {
      req.response.write(
        jsonEncode({
          'id': 'chat_1',
          'choices': [
            {
              'index': 0,
              'message': {'role': 'assistant', 'content': 'ok'},
              'finish_reason': 'stop',
            },
          ],
          'usage': {
            'prompt_tokens': 5,
            'completion_tokens': 5,
            'total_tokens': 10,
          },
        }),
      );
    }
    await req.response.close();
  }
}

void main() {
  late _CaptureServer server;
  late Directory workspace;
  late String smallPngPath;
  late Uint8List smallPngBytes;
  var requestSeq = 0;

  setUp(() async {
    server = _CaptureServer();
    await server.start();
    workspace = await Directory.systemTemp.createTemp('omnichat_vision_wire');
    smallPngBytes = _smallPng();
    smallPngPath = p.join(workspace.path, 'shot.png');
    await File(smallPngPath).writeAsBytes(smallPngBytes);
  });

  tearDown(() async {
    await server.stop();
    if (await workspace.exists()) {
      await workspace.delete(recursive: true);
    }
  });

  ProviderConfig config({
    ProviderKind kind = ProviderKind.openai,
    required String modelId,
    bool? useResponseApi,
    bool imageOutput = false,
  }) {
    return ProviderConfig(
      id: 'vision-wire-${kind.name}-$modelId',
      enabled: true,
      name: 'vision-wire',
      apiKey: 'key',
      baseUrl: server.baseUrl,
      providerType: kind,
      useResponseApi: useResponseApi,
      models: <String>[modelId],
      modelOverrides: <String, dynamic>{
        modelId: <String, dynamic>{
          'input': <String>['text', 'image'],
          'inputV': 2,
          'output': <String>[imageOutput ? 'image' : 'text'],
        },
      },
    );
  }

  Future<List<dynamic>> send(
    ProviderConfig cfg,
    String modelId,
    List<Map<String, dynamic>> messages, {
    List<String>? userImagePaths,
    bool stream = false,
    VisionImageProfile profile = VisionImageProfile.user,
  }) async {
    requestSeq++;
    return ChatApiService.sendMessageStream(
      config: cfg,
      modelId: modelId,
      messages: messages,
      userImagePaths: userImagePaths,
      stream: stream,
      requestId: 'vision-wire-$requestSeq',
      visionImageProfile: profile,
    ).toList();
  }

  Map<String, dynamic> lastBody() => server.bodies.last;

  test('Claude normalizes history and current user images', () async {
    final second = p.join(workspace.path, 'second.png');
    await File(second).writeAsBytes(smallPngBytes);
    final cfg = config(kind: ProviderKind.claude, modelId: 'claude-test-model');
    await send(cfg, 'claude-test-model', <Map<String, dynamic>>[
      <String, dynamic>{
        'role': 'user',
        'content': 'First ![shot]($smallPngPath)',
      },
      <String, dynamic>{'role': 'assistant', 'content': 'ok'},
      <String, dynamic>{'role': 'user', 'content': 'Second [image:$second]'},
    ]);

    final messages = (lastBody()['messages'] as List).cast<Map>();
    final imageBlocks = messages
        .expand((m) => (m['content'] is List) ? m['content'] as List : const [])
        .cast<Map>()
        .where((b) => b['type'] == 'image')
        .toList();
    expect(imageBlocks, hasLength(2));
    for (final block in imageBlocks) {
      expect(block['source']['type'], 'base64');
      expect(block['source']['media_type'], 'image/png');
    }
    final texts = messages
        .expand((m) => (m['content'] is List) ? m['content'] as List : const [])
        .cast<Map>()
        .where((b) => b['type'] == 'text')
        .map((b) => (b['text'] ?? '').toString())
        .toList();
    expect(texts.any((t) => t.contains('[image:')), isFalse);
    expect(texts.any((t) => t.contains('![')), isFalse);
    expect(texts, contains('First'));
    expect(texts, contains('Second'));
  });

  test('assistant local images follow the four-protocol contract', () async {
    final assistantImage = p.join(workspace.path, 'assistant.png');
    await File(assistantImage).writeAsBytes(smallPngBytes);
    final messages = <Map<String, dynamic>>[
      <String, dynamic>{'role': 'user', 'content': 'hi'},
      <String, dynamic>{
        'role': 'assistant',
        'content': 'drew ![img]($assistantImage)',
      },
      <String, dynamic>{'role': 'user', 'content': 'look'},
    ];

    // Claude: light placeholder, never base64 in assistant text.
    final claudeCfg = config(
      kind: ProviderKind.claude,
      modelId: 'claude-test-model',
    );
    await send(claudeCfg, 'claude-test-model', messages);
    final claudeMsgs = (lastBody()['messages'] as List).cast<Map>();
    final claudeAssistant = claudeMsgs.firstWhere(
      (m) => m['role'] == 'assistant',
    );
    expect(
      claudeAssistant['content'],
      contains('[assistant image: assistant.png]'),
    );
    expect(claudeAssistant['content'], isNot(contains('data:image')));

    // OpenAI Chat Completions: same lightweight placeholder.
    server.clear();
    const chatModel = 'gpt-test-model';
    final chatCfg = config(modelId: chatModel);
    await send(chatCfg, chatModel, messages);
    final chatMsgs = (lastBody()['messages'] as List).cast<Map>();
    final chatAssistant = chatMsgs.firstWhere((m) => m['role'] == 'assistant');
    expect(chatAssistant['content'], isA<String>());
    expect(
      chatAssistant['content'],
      contains('[assistant image: assistant.png]'),
    );
    expect(chatAssistant['content'], isNot(contains('data:image')));

    // Responses: assistant text stays clean; the normalized image rides the
    // tail user turn as input_image.
    server.clear();
    const responsesModel = 'gpt-test-model';
    final responsesCfg = config(modelId: responsesModel, useResponseApi: true);
    await send(responsesCfg, responsesModel, messages);
    final input = (lastBody()['input'] as List).cast<Map>();
    final responsesAssistant = input.firstWhere(
      (item) => item['type'] == 'message' && item['role'] == 'assistant',
    );
    expect(
      jsonEncode(responsesAssistant['content']),
      contains('[assistant image: assistant.png]'),
    );
    expect(
      jsonEncode(responsesAssistant['content']),
      isNot(contains('data:image')),
    );
    final tailUser = input.lastWhere((item) => item['role'] == 'user');
    final tailParts = (tailUser['content'] as List).cast<Map>();
    final tailImage = tailParts.firstWhere(
      (part) => part['type'] == 'input_image',
    );
    expect(tailImage['image_url'], startsWith('data:image/png;base64,'));

    // Gemini: assistant/model turn carries the normalized inline_data.
    server.clear();
    const geminiModel = 'gemini-2.5-pro-test';
    final geminiCfg = config(kind: ProviderKind.google, modelId: geminiModel);
    await send(geminiCfg, geminiModel, messages);
    final contents = (lastBody()['contents'] as List).cast<Map>();
    final modelTurn = contents.firstWhere((c) => c['role'] == 'model');
    final modelParts = (modelTurn['parts'] as List).cast<Map>();
    expect(modelParts.any((part) => part['inline_data'] != null), isTrue);
    final inline =
        modelParts.firstWhere(
              (part) => part['inline_data'] != null,
            )['inline_data']
            as Map;
    expect(inline['mime_type'], 'image/png');
    expect(
      modelParts.map((part) => (part['text'] ?? '').toString()).join(),
      isNot(contains('[assistant image')),
    );
  });

  test('Chat & Responses carry normalized pass-through bytes', () async {
    final messages = <Map<String, dynamic>>[
      <String, dynamic>{'role': 'user', 'content': 'see [image:$smallPngPath]'},
    ];
    const model = 'gpt-test-model';
    final expectedUrl = 'data:image/png;base64,${base64Encode(smallPngBytes)}';

    final chatCfg = config(modelId: model, useResponseApi: false);
    await send(chatCfg, model, messages);
    final chatMessages = (lastBody()['messages'] as List).cast<Map>();
    final userParts = (chatMessages.last['content'] as List).cast<Map>();
    final chatImage = userParts.firstWhere(
      (part) => part['type'] == 'image_url',
    );
    expect(chatImage['image_url']['url'], expectedUrl);

    server.clear();
    final responsesCfg = config(modelId: model, useResponseApi: true);
    await send(responsesCfg, model, messages);
    final input = (lastBody()['input'] as List).cast<Map>();
    final user = input.lastWhere((item) => item['role'] == 'user');
    final parts = (user['content'] as List).cast<Map>();
    final image = parts.firstWhere((part) => part['type'] == 'input_image');
    expect(image['image_url'], expectedUrl);
  });

  test('Gemini stream and non-stream carry normalized inline_data', () async {
    final messages = <Map<String, dynamic>>[
      <String, dynamic>{'role': 'user', 'content': 'see [image:$smallPngPath]'},
    ];
    const model = 'gemini-2.5-pro-test';
    final cfg = config(kind: ProviderKind.google, modelId: model);
    final expectedB64 = base64Encode(smallPngBytes);

    await send(cfg, model, messages, stream: false);
    var contents = (lastBody()['contents'] as List).cast<Map>();
    var userParts = (contents.last['parts'] as List).cast<Map>();
    var inline =
        userParts.firstWhere(
              (part) => part['inline_data'] != null,
            )['inline_data']
            as Map;
    expect(inline['mime_type'], 'image/png');
    expect(inline['data'], expectedB64);

    server.clear();
    await send(cfg, model, messages, stream: true);
    contents = (lastBody()['contents'] as List).cast<Map>();
    userParts = (contents.last['parts'] as List).cast<Map>();
    inline =
        userParts.firstWhere(
              (part) => part['inline_data'] != null,
            )['inline_data']
            as Map;
    expect(inline['mime_type'], 'image/png');
    expect(inline['data'], expectedB64);
  });

  test(
    'OCR profile keeps a large compact PNG lossless vs user profile',
    () async {
      final noisy = _noisePng(400, 400);
      expect(noisy.length, greaterThan(150 * 1024));
      final path = p.join(workspace.path, 'ocr.png');
      await File(path).writeAsBytes(noisy);
      final messages = <Map<String, dynamic>>[
        <String, dynamic>{'role': 'user', 'content': 'recognize'},
      ];
      const model = 'gpt-test-model';
      final cfg = config(modelId: model);

      await send(
        cfg,
        model,
        messages,
        userImagePaths: <String>[path],
        profile: VisionImageProfile.ocr,
      );
      var userContent =
          ((lastBody()['messages'] as List).last['content'] as List)
              .cast<Map>();
      var image = userContent.firstWhere((part) => part['type'] == 'image_url');
      expect(image['image_url']['url'], startsWith('data:image/png;base64,'));

      server.clear();
      await send(
        cfg,
        model,
        messages,
        userImagePaths: <String>[path],
        profile: VisionImageProfile.user,
      );
      userContent = ((lastBody()['messages'] as List).last['content'] as List)
          .cast<Map>();
      image = userContent.firstWhere((part) => part['type'] == 'image_url');
      expect(image['image_url']['url'], startsWith('data:image/jpeg;base64,'));
    },
  );

  test('empty planned text still carries an empty text block', () async {
    const model = 'deepseek-v4-test';
    final cfg = config(modelId: model);
    await send(cfg, model, <Map<String, dynamic>>[
      <String, dynamic>{'role': 'user', 'content': '[image:$smallPngPath]'},
    ]);
    final messages = (lastBody()['messages'] as List).cast<Map>();
    final parts = (messages.last['content'] as List).cast<Map>();
    expect(parts.first['type'], 'text');
    expect(parts.first['text'], '');
    expect(parts.any((part) => part['type'] == 'image_url'), isTrue);
  });

  test(
    'OpenAI Chat keeps string content when markup yields no media',
    () async {
      const model = 'deepseek-v4-test';
      final cfg = config(modelId: model);
      final missing = p.join(workspace.path, 'missing.png');
      final raw = 'README ![logo]($missing) and [image:$missing]';
      await send(cfg, model, <Map<String, dynamic>>[
        <String, dynamic>{'role': 'user', 'content': raw},
      ]);
      final messages = (lastBody()['messages'] as List).cast<Map>();
      expect(messages.last['content'], isA<String>());
      expect(messages.last['content'], contains('README'));
      expect(messages.last['content'], isNot(contains('data:image')));
    },
  );

  test(
    'Gemini hides thought-signature comments when model images are planned',
    () async {
      final generated = p.join(workspace.path, 'generated.png');
      await File(generated).writeAsBytes(smallPngBytes);
      const model = 'gemini-3-pro-test';
      final cfg = config(kind: ProviderKind.google, modelId: model);
      const payload = '{"text":{"k":"thoughtSignature","v":"sig123"}}';
      final sigMessage =
          'drew ![img]($generated)\n'
          '<!-- gemini_thought_signatures:$payload -->';
      await send(cfg, model, <Map<String, dynamic>>[
        <String, dynamic>{'role': 'user', 'content': 'draw'},
        <String, dynamic>{
          'role': 'assistant',
          'content': sigMessage,
          '_provider_id': cfg.id,
        },
        <String, dynamic>{'role': 'user', 'content': 'next'},
      ]);
      final contents = (lastBody()['contents'] as List).cast<Map>();
      final modelTurn = contents.firstWhere((c) => c['role'] == 'model');
      final modelParts = (modelTurn['parts'] as List).cast<Map>();
      final joinedText = modelParts
          .map((part) => (part['text'] ?? '').toString())
          .join('\n');
      expect(joinedText, isNot(contains('gemini_thought_signatures')));
      expect(joinedText, contains('drew'));
      expect(modelParts.any((part) => part['inline_data'] != null), isTrue);
      expect(
        modelParts.any((part) => part['thoughtSignature'] == 'sig123'),
        isTrue,
      );
    },
  );

  test('Gemini image-only model turn drops the signed comment and keeps the image signature', () async {
    final generated = p.join(workspace.path, 'generated_only.png');
    await File(generated).writeAsBytes(smallPngBytes);
    const model = 'gemini-3-pro-test';
    final cfg = config(kind: ProviderKind.google, modelId: model);
    const payload = '{"images":[{"k":"thoughtSignature","v":"sig123"}]}';
    final sigMessage =
        '![img]($generated)\n'
        '<!-- gemini_thought_signatures:$payload -->';
    await send(cfg, model, <Map<String, dynamic>>[
      <String, dynamic>{'role': 'user', 'content': 'draw'},
      <String, dynamic>{
        'role': 'assistant',
        'content': sigMessage,
        '_provider_id': cfg.id,
      },
      <String, dynamic>{'role': 'user', 'content': 'next'},
    ]);
    final contents = (lastBody()['contents'] as List).cast<Map>();
    final modelTurn = contents.firstWhere((c) => c['role'] == 'model');
    final modelParts = (modelTurn['parts'] as List).cast<Map>();
    expect(modelParts.any((part) => part.containsKey('text')), isFalse);
    final inlinePart = modelParts.firstWhere(
      (part) => part['inline_data'] != null,
    );
    expect(inlinePart['thoughtSignature'], 'sig123');
    expect(
      jsonEncode(modelParts),
      isNot(contains('gemini_thought_signatures')),
    );
  });

  test('direct image-model chat stays on the Images API (no image_url)', () async {
    final noisy = _noisePng(400, 400);
    final path = p.join(workspace.path, 'source.png');
    await File(path).writeAsBytes(noisy);
    const model = 'gpt-image-1';
    final cfg = config(modelId: model, imageOutput: true);
    await send(
      cfg,
      model,
      <Map<String, dynamic>>[
        <String, dynamic>{'role': 'user', 'content': 'edit this'},
      ],
      userImagePaths: <String>[path],
    );

    expect(server.paths.any((path) => path.contains('/images/edits')), isTrue);
    expect(
      server.paths.any((path) => path.contains('/chat/completions')),
      isFalse,
    );
    // The multipart upload must carry the original PNG, not a normalized JPEG.
    final raw = server.rawBodies.first;
    expect(_containsBytes(raw, <int>[0x89, 0x50, 0x4E, 0x47]), isTrue);
    expect(_containsBytes(raw, <int>[0xFF, 0xD8, 0xFF]), isFalse);
  });

  test('remote markdown images in user and assistant turns never probe HEAD or attach remote vision blocks', () async {
    final probeUrl = '${server.baseUrl}/probe.png';
    final userText = 'check ![u]($probeUrl)';
    final assistantText = 'here ![a]($probeUrl)';
    final messages = <Map<String, dynamic>>[
      <String, dynamic>{'role': 'user', 'content': userText},
      <String, dynamic>{'role': 'assistant', 'content': assistantText},
      <String, dynamic>{'role': 'user', 'content': 'thanks'},
    ];

    // 1. OpenAI Responses
    await send(
      config(modelId: 'gpt-test-model', useResponseApi: true),
      'gpt-test-model',
      messages,
    );
    expect(server.methods, isNot(contains('HEAD')));
    expect(server.paths, isNot(contains('/probe.png')));
    final responsesEncoded = jsonEncode(lastBody());
    expect(responsesEncoded, isNot(contains('"input_image"')));
    expect(responsesEncoded, contains(userText));
    expect(responsesEncoded, contains(assistantText));

    // 2. OpenAI Chat Completions
    server.clear();
    await send(
      config(modelId: 'gpt-test-model', useResponseApi: false),
      'gpt-test-model',
      messages,
    );
    expect(server.methods, isNot(contains('HEAD')));
    expect(server.paths, isNot(contains('/probe.png')));
    final chatMsgs = (lastBody()['messages'] as List).cast<Map>();
    expect(chatMsgs[0]['content'], userText);
    expect(chatMsgs[1]['content'], assistantText);
    expect(jsonEncode(lastBody()), isNot(contains('"image_url"')));

    // 3. Claude
    server.clear();
    await send(
      config(kind: ProviderKind.claude, modelId: 'claude-test-model'),
      'claude-test-model',
      messages,
    );
    expect(server.methods, isNot(contains('HEAD')));
    expect(server.paths, isNot(contains('/probe.png')));
    final claudeEncoded = jsonEncode(lastBody());
    expect(claudeEncoded, isNot(contains('"type":"image"')));
    expect(claudeEncoded, contains(userText));
    expect(claudeEncoded, contains(assistantText));

    // 4. Gemini
    server.clear();
    await send(
      config(kind: ProviderKind.google, modelId: 'gemini-2.5-pro-test'),
      'gemini-2.5-pro-test',
      messages,
    );
    expect(server.methods, isNot(contains('HEAD')));
    expect(server.paths, isNot(contains('/probe.png')));
    final geminiEncoded = jsonEncode(lastBody());
    expect(geminiEncoded, isNot(contains('"inline_data"')));
    expect(geminiEncoded, contains(userText));
    expect(geminiEncoded, contains(assistantText));
  });
}

Uint8List _smallPng() {
  final image = img.Image(width: 24, height: 16, numChannels: 3);
  img.fill(image, color: img.ColorRgb8(200, 30, 40));
  return Uint8List.fromList(img.encodePng(image));
}

Uint8List _noisePng(int width, int height) {
  final image = img.Image(width: width, height: height, numChannels: 3);
  var seed = 0x1234567;
  for (final pixel in image) {
    seed = (seed * 1664525 + 1013904223) & 0xFFFFFFFF;
    pixel.r = seed & 0xFF;
    pixel.g = (seed >> 8) & 0xFF;
    pixel.b = (seed >> 16) & 0xFF;
  }
  return Uint8List.fromList(img.encodePng(image));
}

bool _containsBytes(Uint8List haystack, List<int> needle) {
  if (needle.isEmpty || needle.length > haystack.length) return false;
  for (var i = 0; i <= haystack.length - needle.length; i++) {
    var ok = true;
    for (var j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) {
        ok = false;
        break;
      }
    }
    if (ok) return true;
  }
  return false;
}
