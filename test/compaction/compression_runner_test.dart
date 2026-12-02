import 'dart:convert';
import 'dart:io';

import 'package:OmniChat/core/models/chat_message.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/chat/compression/compression_prompts.dart';
import 'package:OmniChat/core/services/chat/compression/compression_runner.dart';
import 'package:OmniChat/core/services/chat/compression/turn_range_planner.dart';
import 'package:flutter_test/flutter_test.dart';

class _Fixture {
  _Fixture._(this.server, this.baseUrl);

  final HttpServer server;
  final String baseUrl;
  int requests = 0;
  int failCount = 0;

  static Future<_Fixture> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final fixture = _Fixture._(server, 'http://127.0.0.1:${server.port}/v1');
    server.listen(fixture._handle);
    return fixture;
  }

  Future<void> stop() => server.close(force: true);

  Future<void> _handle(HttpRequest request) async {
    requests++;
    final response = request.response;
    if (requests <= failCount) {
      response.statusCode = HttpStatus.internalServerError;
      response.headers.contentType = ContentType.json;
      response.write('transient');
      await response.close();
      return;
    }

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
            'delta': {'role': 'assistant', 'content': '## Objective\nShip the fix.\n\n'
                '## Current State\nImplementation is in progress.\n\n'
                '## Next Steps\n- Run the tests.'},
            'finish_reason': null,
          },
        ],
      })}',
    );
    response.writeln();
    response.writeln(
      'data: ${jsonEncode({
        'choices': [
          {'index': 0, 'delta': <String, dynamic>{}, 'finish_reason': 'stop'},
        ],
        'usage': {'prompt_tokens': 10, 'completion_tokens': 20, 'total_tokens': 30},
      })}',
    );
    response.writeln();
    response.writeln('data: [DONE]');
    response.writeln();
    await response.close();
  }
}

ProviderConfig _config(String baseUrl) => ProviderConfig(
  id: 'test',
  enabled: true,
  name: 'test',
  apiKey: 'test-key',
  baseUrl: baseUrl,
  providerType: ProviderKind.openai,
  models: const <String>['test-model'],
);

CompressionPlan _plan() => CompressionPlan(
  sourceMessages: <ChatMessage>[
    ChatMessage(
      id: 'm1',
      role: 'user',
      content: 'old history',
      conversationId: 'c1',
      groupId: 'g1',
    ),
  ],
  retainedMessages: const <ChatMessage>[],
  sourceStartGroupId: 'g1',
  sourceEndGroupId: 'g1',
  keepFromGroupId: null,
  sourceTokens: 1000,
  retainedTokens: 0,
  sourceFingerprint: 'fp',
  effectiveKeepTurns: 0,
  adjustedByTokenCap: false,
  rangeHasToolEvents: false,
  availableWindowTokens: 200000,
  rangeHasPendingTools: false,
  retainedTailGroupIds: const <String>[],
  retainedTailGroupFingerprints: const <String, String>{},
);

CompressionRunRequest _request(String baseUrl) => CompressionRunRequest(
  config: _config(baseUrl),
  modelId: 'test-model',
  conversationId: 'c1',
  requestId: 'compression-test',
  prefixMessages: const <Map<String, dynamic>>[
    <String, dynamic>{'role': 'system', 'content': 'You summarize.'},
    <String, dynamic>{'role': 'user', 'content': 'old history'},
  ],
  toolDefs: const <Map<String, dynamic>>[],
  plan: _plan(),
  locale: 'en',
  templateId: kCompressionTemplateGeneral,
  renderSource: (_, __) => 'old history',
);

void main() {
  test(
    'transient retry status chunks do not abort a compression run',
    () async {
      final fixture = await _Fixture.start();
      fixture.failCount = 1;
      try {
        final result = await CompressionRunner.run(_request(fixture.baseUrl));
        expect(
          result.ok,
          isTrue,
          reason: '${result.errorKey}: ${result.errorDetail}',
        );
        expect(result.summary, contains('Objective'));
        expect(fixture.requests, 2);
      } finally {
        await fixture.stop();
      }
    },
    timeout: const Timeout(Duration(seconds: 20)),
  );
}
