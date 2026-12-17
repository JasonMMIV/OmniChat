import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:OmniChat/core/models/provider_oauth.dart';
import 'package:OmniChat/core/services/auth/provider_oauth_adapter.dart';

ProviderOAuthCredentials _credentials() => ProviderOAuthCredentials(
  accessToken: 'a',
  refreshToken: 'r',
  expiresAt: DateTime.now().add(const Duration(hours: 1)),
  sessionId: 's',
);

void main() {
  test(
    'Codex model sync uses the dynamic client version in query and headers',
    () async {
      http.Request? seen;
      final client = MockClient((request) async {
        seen = request;
        return http.Response(
          jsonEncode(<String, dynamic>{
            'models': <Map<String, dynamic>>[
              <String, dynamic>{
                'slug': 'gpt-6.3-astra',
                'display_name': 'Astra',
              },
            ],
          }),
          200,
          headers: const <String, String>{'content-type': 'application/json'},
        );
      });

      await ChatGptOAuthAdapter().fetchModels(
        credentials: _credentials(),
        client: client,
        clientVersion: '0.171.0',
      );

      expect(seen!.url.queryParameters['client_version'], '0.171.0');
      expect(seen!.headers['version'], '0.171.0');
      expect(seen!.headers['user-agent'], contains('codex_cli_rs/0.171.0'));
    },
  );

  test('Codex model sync falls back to the floor version', () async {
    http.Request? seen;
    final client = MockClient((request) async {
      seen = request;
      return http.Response(
        jsonEncode(<String, dynamic>{'models': <dynamic>[]}),
        200,
        headers: const <String, String>{'content-type': 'application/json'},
      );
    });

    await ChatGptOAuthAdapter().fetchModels(
      credentials: _credentials(),
      client: client,
    );

    expect(
      seen!.url.queryParameters['client_version'],
      ProviderOAuthConstants.codexClientVersion,
    );
    expect(seen!.headers['version'], ProviderOAuthConstants.codexClientVersion);
  });
}
