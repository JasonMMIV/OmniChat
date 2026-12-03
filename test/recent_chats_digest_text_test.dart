// The digest call is a utility request: it must not let an always-thinking
// model spend the whole output budget on reasoning, and it must recover from
// providers that reject the Off budget or silently return an empty string.
// `debugGenerateDigestText` exposes the decision path without a provider tree.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/features/home/services/recent_chats_service.dart';

class _ScriptedServer {
  _ScriptedServer(this.script);

  final List<({int status, Map<String, dynamic> body})> script;
  final List<Map<String, dynamic>> requestBodies = <Map<String, dynamic>>[];

  late HttpServer _server;
  late String baseUrl;
  var _index = 0;

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://127.0.0.1:${_server.port}';
    _server.listen((request) async {
      final raw = await utf8.decoder.bind(request).join();
      try {
        requestBodies.add((jsonDecode(raw) as Map).cast<String, dynamic>());
      } catch (_) {}
      final step = script[_index < script.length ? _index : script.length - 1];
      _index += 1;
      request.response.statusCode = step.status;
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(step.body));
      await request.response.close();
    });
  }

  Future<void> stop() => _server.close(force: true);
}

ProviderConfig _config(
  String baseUrl,
  String modelId, {
  Map<String, dynamic> overrides = const <String, dynamic>{},
}) => ProviderConfig(
  id: 'claude-digest-test',
  enabled: true,
  name: 'Digest Test',
  apiKey: 'test-key',
  baseUrl: baseUrl,
  providerType: ProviderKind.claude,
  models: <String>[modelId],
  modelOverrides: <String, dynamic>{modelId: overrides},
);

({int status, Map<String, dynamic> body}) _text(String value) => (
  status: 200,
  body: <String, dynamic>{
    'content': <Map<String, dynamic>>[
      <String, dynamic>{'type': 'text', 'text': value},
    ],
  },
);
void main() {
  setUp(RecentChatsService.debugResetDigestThinkingCache);

  test(
    'an always-thinking model starts wide and retries an empty answer',
    () async {
      const modelId = 'claude-always-on';
      final server = _ScriptedServer(
        <({int status, Map<String, dynamic> body})>[
          (
            status: 200,
            body: <String, dynamic>{
              'content': <Map<String, dynamic>>[
                <String, dynamic>{'type': 'thinking', 'thinking': 'private'},
              ],
            },
          ),
          _text('the digest'),
        ],
      );
      await server.start();
      try {
        final text = await RecentChatsService.debugGenerateDigestText(
          config: _config(
            server.baseUrl,
            modelId,
            overrides: <String, dynamic>{
              'reasoning': <String, dynamic>{'thinkingAlwaysOn': true},
            },
          ),
          providerKey: 'p',
          modelId: modelId,
          prompt: 'summarise',
        );
        expect(text, 'the digest');
        expect(server.requestBodies, hasLength(2));
        expect(server.requestBodies.first['max_tokens'], 1500);
        expect(
          (server.requestBodies.first['thinking'] as Map)['type'],
          'adaptive',
        );
        expect(server.requestBodies.last['max_tokens'], 3000);
      } finally {
        await server.stop();
      }
    },
  );

  test(
    'a normal model keeps the tight 600 cap and disables thinking',
    () async {
      const modelId = 'claude-3-5-sonnet-20241022';
      final server = _ScriptedServer(
        <({int status, Map<String, dynamic> body})>[_text('the digest')],
      );
      await server.start();
      try {
        final text = await RecentChatsService.debugGenerateDigestText(
          config: _config(server.baseUrl, modelId),
          providerKey: 'p',
          modelId: modelId,
          prompt: 'summarise',
        );
        expect(text, 'the digest');
        expect(server.requestBodies, hasLength(1));
        final body = server.requestBodies.single;
        expect(body['max_tokens'], 600);
        expect((body['thinking'] as Map)['type'], 'disabled');
      } finally {
        await server.stop();
      }
    },
  );

  test('a thinking 400 retries once without the Off budget', () async {
    const modelId = 'claude-3-7-sonnet-20250219';
    final server = _ScriptedServer(<({int status, Map<String, dynamic> body})>[
      (
        status: 400,
        body: <String, dynamic>{
          'error': <String, dynamic>{
            'message': 'thinking is not supported for this model',
          },
        },
      ),
      _text('recovered digest'),
    ]);
    await server.start();
    try {
      final text = await RecentChatsService.debugGenerateDigestText(
        config: _config(server.baseUrl, modelId),
        providerKey: 'p',
        modelId: modelId,
        prompt: 'summarise',
      );
      expect(text, 'recovered digest');
      expect(server.requestBodies, hasLength(2));
      final retry = server.requestBodies.last;
      expect(retry.containsKey('thinking'), isFalse);
      expect(retry['max_tokens'], 1500);
    } finally {
      await server.stop();
    }
  });
}
