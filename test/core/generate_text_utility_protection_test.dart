// `generateText` backs utility calls (summary / title / digest). Two failure
// modes are covered here:
// - Claude may return a thinking block before (or between) the answer text;
//   reading only content[0] used to return an empty string;
// - the optional `maxTokens` cap was ignored on the OpenAI non-streaming
//   paths, so a digest could spend an unbounded output budget.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/api/chat_api_service.dart';

class _JsonServer {
  _JsonServer(this.response);

  final Map<String, dynamic> response;
  final List<Map<String, dynamic>> requestBodies = <Map<String, dynamic>>[];

  late HttpServer _server;
  late String baseUrl;

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://127.0.0.1:${_server.port}';
    _server.listen((request) async {
      final raw = await utf8.decoder.bind(request).join();
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          requestBodies.add(decoded.cast<String, dynamic>());
        }
      } catch (_) {}
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(response));
      await request.response.close();
    });
  }

  Future<void> stop() => _server.close(force: true);
}

ProviderConfig _config(
  String baseUrl, {
  required ProviderKind type,
  bool responseApi = false,
  Map<String, dynamic> modelOverrides = const <String, dynamic>{},
}) => ProviderConfig(
  id: '${type.name}-test',
  enabled: true,
  name: 'Utility Test',
  apiKey: 'test-key',
  baseUrl: baseUrl,
  providerType: type,
  useResponseApi: responseApi ? true : null,
  models: const <String>[],
  modelOverrides: modelOverrides,
);

void main() {
  test('Claude joins text blocks and skips a leading thinking block', () async {
    final server = _JsonServer(<String, dynamic>{
      'content': <Map<String, dynamic>>[
        <String, dynamic>{'type': 'thinking', 'thinking': 'private plan'},
        <String, dynamic>{'type': 'text', 'text': 'Digest part one. '},
        <String, dynamic>{'type': 'redacted_thinking', 'data': 'hidden'},
        <String, dynamic>{'type': 'text', 'text': 'Part two.'},
      ],
    });
    await server.start();
    try {
      final text = await ChatApiService.generateText(
        config: _config(server.baseUrl, type: ProviderKind.claude),
        modelId: 'claude-sonnet-4-5',
        prompt: 'Summarise.',
        maxTokens: 600,
      );
      expect(text, 'Digest part one. Part two.');
    } finally {
      await server.stop();
    }
  });

  test('Claude keeps max_tokens strictly above the thinking budget', () async {
    final server = _JsonServer(<String, dynamic>{
      'content': <Map<String, dynamic>>[
        <String, dynamic>{'type': 'thinking', 'thinking': 'reasoning'},
        <String, dynamic>{'type': 'text', 'text': 'answer'},
      ],
    });
    await server.start();
    try {
      final text = await ChatApiService.generateText(
        config: _config(server.baseUrl, type: ProviderKind.claude),
        modelId: 'claude-3-5-sonnet-20241022',
        prompt: 'Summarise.',
        thinkingBudget: 1024,
        maxTokens: 600,
      );
      expect(text, 'answer');
      expect(server.requestBodies, hasLength(1));
      final body = server.requestBodies.single;
      final maxTokens = body['max_tokens'] as int;
      final thinking = body['thinking'] as Map;
      expect(thinking['budget_tokens'], 1024);
      expect(maxTokens, greaterThan(1024));
    } finally {
      await server.stop();
    }
  });

  test('Claude explicit budget wire still keeps max_tokens above it', () async {
    final server = _JsonServer(<String, dynamic>{
      'content': <Map<String, dynamic>>[
        <String, dynamic>{'type': 'text', 'text': 'answer'},
      ],
    });
    await server.start();
    const modelId = 'claude-3-5-sonnet-20241022';
    try {
      final text = await ChatApiService.generateText(
        config: _config(
          server.baseUrl,
          type: ProviderKind.claude,
          modelOverrides: <String, dynamic>{
            modelId: <String, dynamic>{'reasoningWire': 'claude.budget'},
          },
        ),
        modelId: modelId,
        prompt: 'Summarise.',
        // A null budget still resolves to the documented 1024 minimum when
        // an explicit `claude.budget` wire is selected.
        thinkingBudget: null,
        maxTokens: 600,
      );
      expect(text, 'answer');
      final body = server.requestBodies.single;
      expect((body['thinking'] as Map)['budget_tokens'], 1024);
      expect(body['max_tokens'], greaterThan(1024));
    } finally {
      await server.stop();
    }
  });

  test('OpenAI chat completions receives maxTokens', () async {
    final server = _JsonServer(<String, dynamic>{
      'choices': <Map<String, dynamic>>[
        <String, dynamic>{
          'message': <String, dynamic>{'content': 'ok'},
        },
      ],
    });
    await server.start();
    try {
      final text = await ChatApiService.generateText(
        config: _config(server.baseUrl, type: ProviderKind.openai),
        modelId: 'gpt-4o-mini',
        prompt: 'Summarise.',
        maxTokens: 777,
      );
      expect(text, 'ok');
      expect(server.requestBodies.single['max_tokens'], 777);
    } finally {
      await server.stop();
    }
  });

  test('OpenAI Responses receives max_output_tokens', () async {
    final server = _JsonServer(<String, dynamic>{'output_text': 'ok'});
    await server.start();
    try {
      final text = await ChatApiService.generateText(
        config: _config(
          server.baseUrl,
          type: ProviderKind.openai,
          responseApi: true,
        ),
        modelId: 'gpt-5',
        prompt: 'Summarise.',
        maxTokens: 777,
      );
      expect(text, 'ok');
      expect(server.requestBodies.single['max_output_tokens'], 777);
    } finally {
      await server.stop();
    }
  });
}
