// Plan §A: failed chat requests must write a bounded structured summary to
// logs/wire_errors.log — never the raw request body (image base64, system
// prompts, user text, file paths). Four transports must share the format.
import 'dart:convert';
import 'dart:io';

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/api/chat_api_service.dart';
import 'package:OmniChat/core/services/api/stream_retry_policy.dart';
import 'package:OmniChat/core/services/logging/flutter_logger.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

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

enum _Mode { fail, chatStreamSuccess, textSuccess }

class _CapturedRequest {
  _CapturedRequest({
    required this.path,
    required this.contentType,
    required this.contentLength,
    required this.bodyBytes,
    required this.body,
  });

  final String path;
  final String? contentType;
  final int contentLength;
  final int bodyBytes;
  final String body;
}

class _Fixture {
  late HttpServer server;
  late String baseUrl;
  _Mode mode = _Mode.fail;
  final List<_CapturedRequest> requests = <_CapturedRequest>[];

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://127.0.0.1:${server.port}/v1';
    server.listen(_handle);
  }

  Future<void> stop() => server.close(force: true);

  Future<void> _handle(HttpRequest request) async {
    final bytes = <int>[];
    await for (final chunk in request) {
      bytes.addAll(chunk);
    }
    final body = utf8.decode(bytes, allowMalformed: true);
    requests.add(
      _CapturedRequest(
        path: request.uri.path,
        contentType: request.headers.value('content-type'),
        contentLength: request.contentLength,
        bodyBytes: bytes.length,
        body: body,
      ),
    );

    if (mode == _Mode.fail) {
      request.response.statusCode = HttpStatus.badRequest;
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode({'error': 'mock failure'}));
      await request.response.close();
      return;
    }

    if (mode == _Mode.chatStreamSuccess) {
      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType = ContentType(
        'text',
        'event-stream',
        charset: 'utf-8',
      );
      request.response.write(
        'data: ${jsonEncode({
          'choices': [
            {
              'index': 0,
              'delta': {'role': 'assistant', 'content': 'ok'},
              'finish_reason': null,
            },
          ],
          'object': 'chat.completion.chunk',
        })}\n\n',
      );
      request.response.write(
        'data: ${jsonEncode({
          'choices': [
            {'index': 0, 'delta': {}, 'finish_reason': 'stop'},
          ],
          'usage': {'prompt_tokens': 1, 'completion_tokens': 1, 'total_tokens': 2},
        })}\n\n',
      );
      request.response.write('data: [DONE]\n\n');
      await request.response.close();
      return;
    }

    // textSuccess: shape the response like the provider the path belongs to.
    request.response.statusCode = HttpStatus.ok;
    request.response.headers.contentType = ContentType.json;
    final path = request.uri.path;
    if (path.contains('messages')) {
      request.response.write(
        jsonEncode({
          'content': [
            {'type': 'text', 'text': 'ok'},
          ],
        }),
      );
    } else if (path.contains('generateContent')) {
      request.response.write(
        jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': 'ok'},
                ],
              },
            },
          ],
        }),
      );
    } else {
      request.response.write(
        jsonEncode({
          'choices': [
            {
              'message': {'content': 'ok'},
            },
          ],
        }),
      );
    }
    await request.response.close();
  }
}

void main() {
  // Deliberately NO TestWidgetsFlutterBinding: it installs HttpOverrides that
  // turn every real request into a 400 without hitting the local server.
  late Directory tempDir;
  late PathProviderPlatform previous;
  late _Fixture fixture;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('omnichat_wire_log_');
    previous = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _FakePathProviderPlatform(tempDir.path);
  });

  tearDownAll(() async {
    await FlutterLogger.closeWireSinkForTest();
    PathProviderPlatform.instance = previous;
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  setUp(() async {
    fixture = _Fixture();
    await fixture.start();
  });

  tearDown(() async {
    await fixture.stop();
  });

  File wireLog() => File('${tempDir.path}/logs/wire_errors.log');

  Future<String> waitForLogContaining(String needle) async {
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (DateTime.now().isBefore(deadline)) {
      if (wireLog().existsSync()) {
        final text = await wireLog().readAsString();
        if (text.contains(needle)) return text;
      }
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    throw StateError('wire_errors.log never contained "$needle"');
  }

  ProviderConfig configFor(ProviderKind kind, {bool useResponseApi = false}) =>
      ProviderConfig(
        id: 'test-${kind.name}',
        enabled: true,
        name: 'test',
        apiKey: 'test-key',
        baseUrl: fixture.baseUrl,
        providerType: kind,
        useResponseApi: useResponseApi,
        models: const ['gpt-test', 'claude-sonnet-4-5', 'gemini-2.5-flash'],
      );

  test('successful requests never write the wire log', () async {
    fixture.mode = _Mode.chatStreamSuccess;
    final chunks = await ChatApiService.sendMessageStream(
      config: configFor(ProviderKind.openai),
      modelId: 'gpt-test',
      messages: const [
        {'role': 'user', 'content': 'hello'},
      ],
      requestId: 'req-success',
    ).toList();

    expect(chunks.last.isDone, isTrue);
    expect(fixture.requests, hasLength(1));
    // Order-independent: no summary line for this request id, even when a
    // previous test already created the log file.
    expect(
      wireLog().existsSync() ? await wireLog().readAsString() : '',
      isNot(contains('req-success')),
    );
  });

  test('four transports write the same bounded, body-free summary', () async {
    fixture.mode = _Mode.fail;
    const base64Sentinel = 'data:image/png;base64,U0VOVElORUxFTl9CQVNFNjQ=';
    const pathSentinel = '/secret/photo.png';

    Future<void> failOnce({
      required ProviderKind kind,
      required String modelId,
      required String requestId,
      required String sentinel,
      bool stream = true,
      bool useResponseApi = false,
    }) async {
      final before = fixture.requests.length;
      await expectLater(
        ChatApiService.sendMessageStream(
          config: configFor(kind, useResponseApi: useResponseApi),
          modelId: modelId,
          messages: [
            const {'role': 'system', 'content': 'SYSTEM_SENTINEL_PROMPT'},
            {
              'role': 'user',
              'content': '$sentinel $base64Sentinel [image:$pathSentinel]',
            },
          ],
          requestId: requestId,
          stream: stream,
        ).toList(),
        throwsA(isA<ApiHttpException>()),
      );

      expect(fixture.requests, hasLength(before + 1));
      final captured = fixture.requests.last;
      expect(captured.contentType, 'application/json');
      expect(captured.contentLength, captured.bodyBytes);
      expect(captured.body, contains(sentinel));
      await waitForLogContaining('req:$requestId');
    }

    await failOnce(
      kind: ProviderKind.openai,
      modelId: 'gpt-test',
      requestId: 'req-openai',
      sentinel: 'SENTINEL_OPENAI_TEXT',
    );
    await failOnce(
      kind: ProviderKind.claude,
      modelId: 'claude-sonnet-4-5',
      requestId: 'req-claude',
      sentinel: 'SENTINEL_CLAUDE_TEXT',
    );
    await failOnce(
      kind: ProviderKind.google,
      modelId: 'gemini-2.5-flash',
      requestId: 'req-gemini-stream',
      sentinel: 'SENTINEL_GEMINI_STREAM_TEXT',
    );
    await failOnce(
      kind: ProviderKind.google,
      modelId: 'gemini-2.5-flash',
      requestId: 'req-gemini-nonstream',
      sentinel: 'SENTINEL_GEMINI_NONSTREAM_TEXT',
      stream: false,
    );
    await failOnce(
      kind: ProviderKind.openai,
      modelId: 'gpt-test',
      requestId: 'req-responses',
      sentinel: 'SENTINEL_RESPONSES_TEXT',
      useResponseApi: true,
    );

    final text = await wireLog().readAsString();

    // Every summary line has the shared format and bounded length.
    final summaries = text
        .split('\n')
        .where((line) => line.contains('HTTP error request summary'))
        .toList();
    expect(summaries, hasLength(5));
    for (final line in summaries) {
      expect(line.length, lessThan(1024));
      expect(line, contains('status=400'));
      expect(line, contains(RegExp(r'bodyBytes=\d+/33554432')));
      expect(line, contains('profile=user'));
      expect(line, contains('images='));
      expect(line, contains('toolImages='));
      expect(line, contains('base64='));
      expect(line, contains('passThrough='));
      expect(line, contains('omitted='));
    }
    expect(summaries[0], contains('target=openAiChat'));
    expect(summaries[1], contains('target=claude'));
    expect(summaries[2], contains('target=gemini'));
    expect(summaries[3], contains('target=gemini'));
    expect(summaries[4], contains('target=responses'));

    // Labels distinguish the wire paths; Responses has its own dialect label.
    expect(text, contains('openai chat-completions/stream main request'));
    expect(text, contains('openai responses/stream main request'));
    expect(text, contains('claude messages stream'));
    expect(text, contains('gemini streamGenerateContent'));
    expect(text, contains('gemini generateContent'));

    // No raw request content: no base64, data URI, path, prompt or user text.
    expect(text, isNot(contains('U0VOVElORUxFTl9CQVNFNjQ=')));
    expect(text, isNot(contains('data:image/')));
    expect(text, isNot(contains(pathSentinel)));
    expect(text, isNot(contains('photo.png')));
    expect(text, isNot(contains('SYSTEM_SENTINEL_PROMPT')));
    expect(text, isNot(contains('SENTINEL_OPENAI_TEXT')));
    expect(text, isNot(contains('SENTINEL_CLAUDE_TEXT')));
    expect(text, isNot(contains('SENTINEL_GEMINI_STREAM_TEXT')));
    expect(text, isNot(contains('SENTINEL_GEMINI_NONSTREAM_TEXT')));
    expect(text, isNot(contains('SENTINEL_RESPONSES_TEXT')));
  });

  test('generateText uses JSON bytes for all three protocols', () async {
    fixture.mode = _Mode.textSuccess;

    expect(
      await ChatApiService.generateText(
        config: configFor(ProviderKind.openai),
        modelId: 'gpt-test',
        prompt: 'hi',
      ),
      'ok',
    );
    expect(
      await ChatApiService.generateText(
        config: configFor(ProviderKind.claude),
        modelId: 'claude-sonnet-4-5',
        prompt: 'hi',
      ),
      'ok',
    );
    expect(
      await ChatApiService.generateText(
        config: configFor(ProviderKind.google),
        modelId: 'gemini-2.5-flash',
        prompt: 'hi',
      ),
      'ok',
    );

    expect(fixture.requests, hasLength(3));
    for (final request in fixture.requests) {
      expect(request.contentType, 'application/json');
      expect(request.contentLength, request.bodyBytes);
      expect(request.body, contains('"hi"'));
    }
  });
}
