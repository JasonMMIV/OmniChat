// `ChatApiService.clientForTool` must abort in-flight generations on close:
// `DioHttpClient.close()` alone is a graceful close, so the image tool wraps it
// with a CancelToken. Without this, Stop would leave a generation billing.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/api/chat_api_service.dart';

ProviderConfig _cfg(int port) => ProviderConfig(
  id: 'oa',
  enabled: true,
  name: 'oa',
  apiKey: 'test-key',
  baseUrl: 'http://127.0.0.1:$port/v1',
  providerType: ProviderKind.openai,
);

void main() {
  test('close() aborts an in-flight request', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() async {
      await server.close(force: true);
    });
    final seen = Completer<void>();
    server.listen((request) async {
      if (!seen.isCompleted) seen.complete();
      // Keep the request pending until the client aborts it.
      await Future<void>.delayed(const Duration(seconds: 10));
      try {
        request.response.statusCode = HttpStatus.ok;
        await request.response.close();
      } catch (_) {}
    });

    final client = ChatApiService.clientForTool(_cfg(server.port));
    final future = client.post(
      Uri.parse('http://127.0.0.1:${server.port}/v1/images/generations'),
      body: '{"model":"gpt-image-1","prompt":"a cat"}',
    );
    await seen.future;
    client.close();

    await expectLater(future, throwsA(isA<http.ClientException>()));
  });

  test('a closed client refuses new requests', () async {
    final client = ChatApiService.clientForTool(_cfg(9));
    client.close();
    await expectLater(
      client.get(Uri.parse('http://127.0.0.1:9/v1/images/generations')),
      throwsA(isA<http.ClientException>()),
    );
  });
}
