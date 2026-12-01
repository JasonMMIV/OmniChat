// PR 1 of docs/子代理並行實作計畫.md: live 429 behaviour of the L1 retry loop.

import 'dart:convert';
import 'dart:io';

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/api/chat_api_service.dart';
import 'package:OmniChat/core/services/api/stream_retry_policy.dart';
import 'package:flutter_test/flutter_test.dart';

class _Config {
  _Config({
    this.status = HttpStatus.tooManyRequests,
    this.headers = const <String, String>{},
    this.body = 'rate limited',
    this.failCount = 1 << 20,
  });

  final int status;
  final Map<String, String> headers;
  final String body;
  final int failCount;
}

class _Fixture {
  _Fixture._(this._server, this.baseUrl, this._config);

  final HttpServer _server;
  final String baseUrl;
  final _Config _config;
  int requests = 0;

  static Future<_Fixture> start(_Config config) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final fixture = _Fixture._(
      server,
      'http://127.0.0.1:${server.port}/v1',
      config,
    );
    server.listen(fixture._handle);
    return fixture;
  }

  Future<void> stop() => _server.close(force: true);

  Future<void> _handle(HttpRequest request) async {
    requests++;
    final response = request.response;
    if (requests > _config.failCount) {
      response.statusCode = HttpStatus.ok;
      response.headers.contentType = ContentType(
        'text',
        'event-stream',
        charset: 'utf-8',
      );
      response.writeln(
        'data: ${jsonEncode({
          'choices': [
            {
              'index': 0,
              'delta': {'role': 'assistant', 'content': 'ok'},
              'finish_reason': null,
            },
          ],
        })}',
      );
      response.writeln();
      response.writeln(
        'data: ${jsonEncode({
          'choices': [
            {
              'index': 0,
              'delta': <String, dynamic>{},
              'finish_reason': 'stop',
            },
          ],
          'usage': {
            'prompt_tokens': 1,
            'completion_tokens': 1,
            'total_tokens': 2,
          },
        })}',
      );
      response.writeln();
      response.writeln('data: [DONE]');
      response.writeln();
      await response.close();
      return;
    }
    response.statusCode = _config.status;
    response.headers.contentType = ContentType.json;
    _config.headers.forEach(response.headers.set);
    response.write(_config.body);
    await response.close();
  }
}

ProviderConfig _configFor(String baseUrl) => ProviderConfig(
  id: 'test',
  enabled: true,
  name: 'test',
  apiKey: 'k',
  baseUrl: baseUrl,
  providerType: ProviderKind.openai,
  models: const <String>['m'],
);

Stream<ChatStreamChunk> _run(
  _Fixture fixture, {
  required StreamRetryPolicy retryPolicy,
  required String requestId,
}) => ChatApiService.sendMessageStream(
  config: _configFor(fixture.baseUrl),
  modelId: 'm',
  messages: const <Map<String, dynamic>>[
    {'role': 'user', 'content': 'hi'},
  ],
  requestId: requestId,
  retryPolicy: retryPolicy,
);

void main() {
  // Deliberately no TestWidgetsFlutterBinding.ensureInitialized(): the binding
  // installs HttpOverrides that answer every request with 400.
  tearDown(() {
    ChatApiService.cancelRequest('r1');
    ChatApiService.cancelRequest('r2');
    ChatApiService.cancelRequest('r3');
    ChatApiService.cancelRequest('r4');
  });

  test('subagent policy honours Retry-After and retries once', () async {
    final fixture = await _Fixture.start(
      _Config(
        headers: const <String, String>{'retry-after-ms': '2500'},
        failCount: 1,
      ),
    );
    try {
      final chunks = <ChatStreamChunk>[];
      await for (final chunk in _run(
        fixture,
        retryPolicy: StreamRetryPolicy.subagent(),
        requestId: 'r1',
      )) {
        chunks.add(chunk);
      }
      expect(fixture.requests, 2);
      final retry = chunks.where((c) => c.errorKind != null).toList();
      expect(retry, hasLength(1));
      expect(retry.single.nextRetryInMs, 2500);
      expect(chunks.any((c) => c.content == 'ok'), isTrue);
    } finally {
      await fixture.stop();
    }
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('run-wide budget refuses an over-long wait without sleeping', () async {
    final fixture = await _Fixture.start(
      _Config(headers: const <String, String>{'retry-after-ms': '5000'}),
    );
    try {
      final budget = RateLimitWaitBudget(maxTotalMs: 100);
      final stopwatch = Stopwatch()..start();
      Object? error;
      try {
        await for (final _ in _run(
          fixture,
          retryPolicy: StreamRetryPolicy.subagent(waitBudget: budget),
          requestId: 'r2',
        )) {}
      } catch (e) {
        error = e;
      }
      stopwatch.stop();
      expect(fixture.requests, 1);
      expect(error, isA<ApiHttpException>());
      expect((error as ApiHttpException).statusCode, 429);
      expect(stopwatch.elapsedMilliseconds, lessThan(1500));
      expect(budget.usedMs, 0);
    } finally {
      await fixture.stop();
    }
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('hard-quota 429 terminates immediately', () async {
    final fixture = await _Fixture.start(
      _Config(body: 'insufficient_quota'),
    );
    try {
      Object? error;
      try {
        await for (final _ in _run(
          fixture,
          retryPolicy: StreamRetryPolicy.subagent(
            waitBudget: RateLimitWaitBudget(maxTotalMs: 120000),
          ),
          requestId: 'r3',
        )) {}
      } catch (e) {
        error = e;
      }
      expect(fixture.requests, 1);
      expect(error, isA<ApiHttpException>());
    } finally {
      await fixture.stop();
    }
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('cancel during the backoff throws StreamCancelledException', () async {
    final fixture = await _Fixture.start(
      _Config(headers: const <String, String>{'retry-after-ms': '10000'}),
    );
    try {
      final budget = RateLimitWaitBudget(maxTotalMs: 120000);
      final stopwatch = Stopwatch()..start();
      Object? error;
      try {
        await for (final chunk in _run(
          fixture,
          retryPolicy: StreamRetryPolicy.subagent(waitBudget: budget),
          requestId: 'r4',
        )) {
          if (chunk.errorKind != null) {
            ChatApiService.cancelRequest('r4');
          }
        }
      } catch (e) {
        error = e;
      }
      stopwatch.stop();
      expect(error, isA<StreamCancelledException>());
      expect(stopwatch.elapsedMilliseconds, lessThan(3000));
      expect(fixture.requests, 1);
      expect(budget.usedMs, 10000);
    } finally {
      await fixture.stop();
    }
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('HTTP 503 does not consume the 429 wait budget', () async {
    final fixture = await _Fixture.start(
      _Config(status: HttpStatus.serviceUnavailable, failCount: 1),
    );
    try {
      final chunks = <ChatStreamChunk>[];
      await for (final chunk in _run(
        fixture,
        retryPolicy: StreamRetryPolicy.subagent(
          waitBudget: RateLimitWaitBudget(maxTotalMs: 0),
        ),
        requestId: 'r503',
      )) {
        chunks.add(chunk);
      }
      expect(fixture.requests, 2);
      expect(chunks, isNotEmpty);
    } finally {
      await fixture.stop();
    }
  }, timeout: const Timeout(Duration(seconds: 30)));
}
