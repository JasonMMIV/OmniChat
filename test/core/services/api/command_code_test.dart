import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:OmniChat/core/providers/model_provider.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/api/command_code.dart';
import 'package:OmniChat/core/services/api/provider_request_headers.dart';

ProviderConfig _config({
  String id = 'Command Code',
  String baseUrl = kCommandCodeBaseUrl,
  ProviderKind providerType = ProviderKind.openai,
  bool? useResponseApi,
  String? chatPath,
}) {
  return ProviderConfig(
    id: id,
    enabled: true,
    name: id,
    apiKey: 'test-key',
    baseUrl: baseUrl,
    providerType: providerType,
    useResponseApi: useResponseApi,
    chatPath: chatPath,
  );
}

void main() {
  group('isCommandCodeBaseUrl', () {
    test('accepts the exact Command Code Provider API host', () {
      expect(
        isCommandCodeBaseUrl('https://api.commandcode.ai/provider/v1'),
        isTrue,
      );
      expect(
        isCommandCodeBaseUrl('http://api.commandcode.ai/provider/v1'),
        isTrue,
      );
    });

    test('tolerates a scheme-less base URL', () {
      expect(isCommandCodeBaseUrl('api.commandcode.ai/provider/v1'), isTrue);
    });

    test('rejects lookalike and unrelated hosts', () {
      expect(
        isCommandCodeBaseUrl(
          'https://api.commandcode.ai.example.com/provider/v1',
        ),
        isFalse,
      );
      expect(
        isCommandCodeBaseUrl('https://fakeapi.commandcode.ai/provider/v1'),
        isFalse,
      );
      expect(
        isCommandCodeBaseUrl('https://commandcode.ai/provider/v1'),
        isFalse,
      );
      expect(isCommandCodeBaseUrl('https://opencode.ai/zen/v1'), isFalse);
      expect(isCommandCodeBaseUrl(''), isFalse);
    });
  });

  group('commandCodeModelSupportsEndpoint', () {
    test('matches supported endpoints including versioned paths', () {
      final row = <String, dynamic>{
        'supported_endpoints': ['/chat/completions', '/responses'],
      };
      expect(
        commandCodeModelSupportsEndpoint(row, '/chat/completions'),
        isTrue,
      );
      expect(commandCodeModelSupportsEndpoint(row, '/responses'), isTrue);
      expect(commandCodeModelSupportsEndpoint(row, '/messages'), isFalse);
      expect(
        commandCodeModelSupportsEndpoint(<String, dynamic>{
          'supported_endpoints': ['/v1/messages/'],
        }, '/messages'),
        isTrue,
      );
    });

    test('fails open when supported_endpoints is missing or unusable', () {
      expect(
        commandCodeModelSupportsEndpoint(
          <String, dynamic>{},
          '/chat/completions',
        ),
        isTrue,
      );
      expect(
        commandCodeModelSupportsEndpoint(<String, dynamic>{
          'supported_endpoints': <dynamic>[],
        }, '/chat/completions'),
        isTrue,
      );
      expect(
        commandCodeModelSupportsEndpoint(<String, dynamic>{
          'supported_endpoints': 'not-a-list',
        }, '/chat/completions'),
        isTrue,
      );
    });
  });

  group('resolveCommandCodeSessionId', () {
    test('prefers the conversation id', () {
      expect(
        resolveCommandCodeSessionId(
          providerId: 'Command Code',
          baseUrl: kCommandCodeBaseUrl,
          conversationId: ' conv-1 ',
          sessionId: 'session-1',
          requestId: 'request-1',
        ),
        'conv-1',
      );
    });

    test('falls back to session and request ids', () {
      expect(
        resolveCommandCodeSessionId(
          providerId: 'Command Code',
          baseUrl: kCommandCodeBaseUrl,
          sessionId: 'session-1',
          requestId: 'request-1',
        ),
        'session-1',
      );
      expect(
        resolveCommandCodeSessionId(
          providerId: 'Command Code',
          baseUrl: kCommandCodeBaseUrl,
          requestId: 'request-1',
        ),
        'request-1',
      );
    });

    test(
      'skips values the API rejects and uses the deterministic fallback',
      () {
        final first = resolveCommandCodeSessionId(
          providerId: 'Command Code',
          baseUrl: kCommandCodeBaseUrl,
          conversationId: 'x' * 257,
          sessionId: 'bad\nid',
          requestId: 'null',
        );
        final second = resolveCommandCodeSessionId(
          providerId: 'Command Code',
          baseUrl: kCommandCodeBaseUrl,
        );
        expect(first, isNotEmpty);
        expect(first.length, lessThanOrEqualTo(256));
        expect(first, second);
        expect(first, isNot('null'));
      },
    );

    test('uses a stable deterministic fallback when no id exists', () {
      final first = resolveCommandCodeSessionId(
        providerId: 'Command Code',
        baseUrl: kCommandCodeBaseUrl,
      );
      final second = resolveCommandCodeSessionId(
        providerId: 'Command Code',
        baseUrl: kCommandCodeBaseUrl,
      );
      expect(first, isNotEmpty);
      expect(first, second);
    });
  });

  group('providerSessionHeaders', () {
    test('emits the Command Code session header for Command Code configs', () {
      final headers = providerSessionHeaders(
        _config(),
        conversationId: 'conv-1',
      );
      expect(headers[kCommandCodeSessionHeader], 'conv-1');
      expect(headers.containsKey('x-opencode-session'), isFalse);
    });

    test('does not emit Command Code headers for lookalike hosts', () {
      final headers = providerSessionHeaders(
        _config(baseUrl: 'https://api.commandcode.ai.example.com/provider/v1'),
        conversationId: 'conv-1',
      );
      expect(headers, isEmpty);
    });

    test('leaves OpenCode headers unchanged', () {
      final headers = providerSessionHeaders(
        _config(id: 'OpenCode Go', baseUrl: 'https://opencode.ai/zen/go/v1'),
        conversationId: 'conv-1',
      );
      expect(headers['x-opencode-session'], 'conv-1');
      expect(headers.containsKey(kCommandCodeSessionHeader), isFalse);
    });
  });

  group('Command Code model list filtering', () {
    const catalog = <String, dynamic>{
      'data': [
        {
          'id': 'claude-sonnet-4-6',
          'supported_endpoints': ['/messages'],
        },
        {
          'id': 'deepseek/deepseek-v4-flash',
          'supported_endpoints': ['/chat/completions', '/responses'],
        },
        {
          'id': 'deepseek/deepseek-v4-flash-fast',
          'supported_endpoints': ['/chat/completions'],
        },
        {'id': 'legacy-model'},
      ],
    };

    http.Client catalogClient() => MockClient((request) async {
      return http.Response(
        jsonEncode(catalog),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    test(
      'OpenAI transport keeps only rows serving the active endpoint',
      () async {
        ProviderManager.debugClientFactory = (_) => catalogClient();
        addTearDown(() => ProviderManager.debugClientFactory = null);

        final rows = await OpenAIProvider().listModelRows(_config());

        expect(rows.map((r) => r.id), [
          'deepseek/deepseek-v4-flash',
          'deepseek/deepseek-v4-flash-fast',
          'legacy-model',
        ]);
      },
    );

    test('Responses transport keeps only rows serving /responses', () async {
      ProviderManager.debugClientFactory = (_) => catalogClient();
      addTearDown(() => ProviderManager.debugClientFactory = null);

      final rows = await OpenAIProvider().listModelRows(
        _config(useResponseApi: true),
      );

      expect(rows.map((r) => r.id), [
        'deepseek/deepseek-v4-flash',
        'legacy-model',
      ]);
    });

    test('Claude transport keeps only rows serving /messages', () async {
      ProviderManager.debugClientFactory = (_) => catalogClient();
      addTearDown(() => ProviderManager.debugClientFactory = null);

      final rows = await ClaudeProvider().listModelRows(
        _config(providerType: ProviderKind.claude),
      );

      expect(rows.map((r) => r.id), ['claude-sonnet-4-6', 'legacy-model']);
    });

    test('non-Command-Code configs keep every row', () async {
      ProviderManager.debugClientFactory = (_) => catalogClient();
      addTearDown(() => ProviderManager.debugClientFactory = null);

      final rows = await OpenAIProvider().listModelRows(
        _config(id: 'OpenAI', baseUrl: 'https://api.openai.com/v1'),
      );

      expect(rows.map((r) => r.id), [
        'claude-sonnet-4-6',
        'deepseek/deepseek-v4-flash',
        'deepseek/deepseek-v4-flash-fast',
        'legacy-model',
      ]);
    });

    test('versioned chat path filters and unknown path fails open', () async {
      ProviderManager.debugClientFactory = (_) => catalogClient();
      addTearDown(() => ProviderManager.debugClientFactory = null);

      final versioned = await OpenAIProvider().listModelRows(
        _config(chatPath: '/api/v1/chat/completions'),
      );
      expect(versioned.map((r) => r.id), [
        'deepseek/deepseek-v4-flash',
        'deepseek/deepseek-v4-flash-fast',
        'legacy-model',
      ]);

      final unknown = await OpenAIProvider().listModelRows(
        _config(chatPath: '/custom/path'),
      );
      expect(unknown.length, 4);
    });
  });

  group('testConnection session header', () {
    test('OpenAI transport injects CommandCode-Session-Id', () async {
      http.BaseRequest? captured;
      ProviderManager.debugClientFactory = (_) => MockClient((request) async {
        captured = request;
        return http.Response(
          '{}',
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      addTearDown(() => ProviderManager.debugClientFactory = null);

      await ProviderManager.testConnection(
        _config(),
        'deepseek/deepseek-v4-flash',
      );

      expect(captured?.url.path.endsWith('/chat/completions'), isTrue);
      expect(captured?.headers['commandcode-session-id'], isNotEmpty);
    });

    test('Claude transport injects CommandCode-Session-Id', () async {
      http.BaseRequest? captured;
      ProviderManager.debugClientFactory = (_) => MockClient((request) async {
        captured = request;
        return http.Response(
          '{}',
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      addTearDown(() => ProviderManager.debugClientFactory = null);

      await ProviderManager.testConnection(
        _config(providerType: ProviderKind.claude),
        'claude-sonnet-4-6',
      );

      expect(captured?.url.path.endsWith('/messages'), isTrue);
      expect(captured?.headers['commandcode-session-id'], isNotEmpty);
      expect(captured?.headers['x-api-key'], 'test-key');
    });
  });

  test('probeReasoning injects CommandCode-Session-Id', () async {
    Map<String, String>? seen;
    final client = MockClient((request) async {
      seen = request.headers;
      return http.Response(
        jsonEncode({
          'choices': [
            {
              'message': {'content': 'ok'},
            },
          ],
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    final summary = await ProviderManager.probeReasoning(
      _config(),
      'deepseek/deepseek-v4-flash',
      client: client,
      efforts: const ['low'],
    );

    expect(summary.baselineOk, isTrue);
    expect(seen?['commandcode-session-id'], isNotEmpty);
  });
}
