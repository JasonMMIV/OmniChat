// Claude thinking-block signature filtering regression tests (P2-2A).
//
// Official Anthropic endpoints reject replayed `thinking` blocks without a
// non-empty `signature`; custom gateways must keep accepting legacy history.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/models/provider_oauth.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/api/chat_api_service.dart';
import 'package:OmniChat/core/services/api/learned_context_windows.dart';
import 'package:OmniChat/core/services/api/learned_max_output_caps.dart';

const String _textResponse =
    '{"id":"msg_test","type":"message","role":"assistant",'
    '"content":[{"type":"text","text":"ok"}],"stop_reason":"end_turn",'
    '"usage":{"input_tokens":1,"output_tokens":1}}';

const String _toolResponse =
    '{"id":"msg_test","type":"message","role":"assistant","content":['
    '{"type":"thinking","thinking":"unsigned"},'
    '{"type":"thinking","thinking":"signed","signature":"sig_ok"},'
    '{"type":"redacted_thinking","data":"opaque"},'
    '{"type":"tool_use","id":"toolu_1","name":"get_weather","input":{"city":"x"}}'
    '],"stop_reason":"tool_use",'
    '"usage":{"input_tokens":1,"output_tokens":1}}';

ProviderConfig _config({required String baseUrl}) => ProviderConfig(
  id: 'p',
  enabled: true,
  name: 'Claude',
  apiKey: 'test-key',
  baseUrl: baseUrl,
  providerType: ProviderKind.claude,
);

List<Map<String, dynamic>> _history() => <Map<String, dynamic>>[
  <String, dynamic>{'role': 'user', 'content': 'hello'},
  <String, dynamic>{
    'role': 'assistant',
    'content': '',
    'tool_calls': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'toolu_1',
        'type': 'function',
        'function': <String, dynamic>{
          'name': 'get_weather',
          'arguments': '{"city":"x"}',
        },
      },
    ],
    'claude_thinking_blocks': <Map<String, dynamic>>[
      <String, dynamic>{
        'type': 'thinking',
        'thinking': 'missing signature',
        'signature': '',
      },
      <String, dynamic>{
        'type': 'thinking',
        'thinking': 'blank signature',
        'signature': '   ',
      },
      <String, dynamic>{
        'type': 'thinking',
        'thinking': 'signed',
        'signature': 'sig_123',
      },
      <String, dynamic>{'type': 'redacted_thinking', 'data': 'opaque'},
    ],
  },
  <String, dynamic>{
    'role': 'tool',
    'tool_call_id': 'toolu_1',
    'name': 'get_weather',
    'content': '{"temperature":20}',
  },
];

List<Map<String, dynamic>> _assistantBlocks(Map<String, dynamic> body) {
  final messages = (body['messages'] as List).cast<Map<String, dynamic>>();
  final assistant = messages.firstWhere((m) => m['role'] == 'assistant');
  return (assistant['content'] as List).cast<Map<String, dynamic>>();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    LearnedMaxOutputCaps.debugReset();
    LearnedContextWindows.debugReset();
  });

  test('official Anthropic drops unsigned thinking on replay', () async {
    final requests = <Map<String, dynamic>>[];
    final client = MockClient((request) async {
      requests.add(jsonDecode(request.body) as Map<String, dynamic>);
      return http.Response(_textResponse, 200);
    });

    await ChatApiService.debugSendClaudeStream(
      client: client,
      config: _config(baseUrl: 'https://api.anthropic.com'),
      modelId: 'claude-sonnet-4-5',
      messages: _history(),
    ).toList();

    expect(requests, hasLength(1));
    final blocks = _assistantBlocks(requests.single);
    final thinkingBlocks = blocks
        .where((b) => b['type'] == 'thinking')
        .toList();
    expect(thinkingBlocks, hasLength(1));
    expect(thinkingBlocks.single['signature'], 'sig_123');
    expect(blocks.where((b) => b['type'] == 'redacted_thinking'), hasLength(1));
  });

  test('custom gateway keeps unsigned thinking on replay', () async {
    final requests = <Map<String, dynamic>>[];
    final client = MockClient((request) async {
      requests.add(jsonDecode(request.body) as Map<String, dynamic>);
      return http.Response(_textResponse, 200);
    });

    await ChatApiService.debugSendClaudeStream(
      client: client,
      config: _config(baseUrl: 'https://gateway.example.com/v1'),
      modelId: 'claude-sonnet-4-5',
      messages: _history(),
    ).toList();

    expect(requests, hasLength(1));
    final blocks = _assistantBlocks(requests.single);
    final thinkingBlocks = blocks
        .where((b) => b['type'] == 'thinking')
        .toList();
    expect(thinkingBlocks, hasLength(3));
    expect(blocks.where((b) => b['type'] == 'redacted_thinking'), hasLength(1));
  });

  test(
    'emitted assistantExtras filter unsigned thinking on official endpoint',
    () async {
      final client = MockClient((request) async {
        return http.Response(_toolResponse, 200);
      });

      final chunks = await ChatApiService.debugSendClaudeStream(
        client: client,
        config: _config(baseUrl: 'https://api.anthropic.com'),
        modelId: 'claude-sonnet-4-5',
        messages: <Map<String, dynamic>>[
          <String, dynamic>{'role': 'user', 'content': 'hello'},
        ],
      ).toList();

      final toolChunk = chunks.firstWhere(
        (c) => c.toolCalls?.isNotEmpty ?? false,
      );
      final extras = toolChunk.assistantExtras;
      expect(extras, isNotNull);
      final thinking = (extras!['claude_thinking_blocks'] as List)
          .cast<Map<String, dynamic>>();
      expect(thinking, hasLength(2));
      expect(thinking.where((b) => b['type'] == 'thinking'), hasLength(1));
      expect(
        thinking.singleWhere((b) => b['type'] == 'thinking')['signature'],
        'sig_ok',
      );
      expect(
        thinking.where((b) => b['type'] == 'redacted_thinking'),
        hasLength(1),
      );
    },
  );

  group('Claude thinking signature requirement', () {
    ProviderConfig variant({
      required String baseUrl,
      OAuthProvider? oauthProvider,
      bool vertexAI = false,
      String? serviceAccountJson,
    }) => ProviderConfig(
      id: 'p',
      enabled: true,
      name: 'Claude',
      apiKey: 'test-key',
      baseUrl: baseUrl,
      providerType: ProviderKind.claude,
      oauthProvider: oauthProvider,
      vertexAI: vertexAI,
      serviceAccountJson: serviceAccountJson,
    );

    test('official Anthropic endpoint requires a signature', () {
      expect(
        ChatApiService.debugClaudeRequiresThinkingSignature(
          variant(baseUrl: 'https://api.anthropic.com'),
        ),
        isTrue,
      );
    });

    test('Claude OAuth requires a signature on any base URL', () {
      expect(
        ChatApiService.debugClaudeRequiresThinkingSignature(
          variant(
            baseUrl: 'https://gateway.example.com/v1',
            oauthProvider: OAuthProvider.claude,
          ),
        ),
        isTrue,
      );
    });

    test('Vertex with a service account requires a signature', () {
      expect(
        ChatApiService.debugClaudeRequiresThinkingSignature(
          variant(
            baseUrl: 'https://us-central1-aiplatform.googleapis.com',
            vertexAI: true,
            serviceAccountJson: '{"type":"service_account"}',
          ),
        ),
        isTrue,
      );
    });

    test('Vertex API-key mode keeps legacy unsigned thinking', () {
      expect(
        ChatApiService.debugClaudeRequiresThinkingSignature(
          variant(
            baseUrl: 'https://us-central1-aiplatform.googleapis.com',
            vertexAI: true,
          ),
        ),
        isFalse,
      );
    });

    test('custom gateway keeps unsigned thinking', () {
      expect(
        ChatApiService.debugClaudeRequiresThinkingSignature(
          variant(baseUrl: 'https://gateway.example.com/v1'),
        ),
        isFalse,
      );
    });
  });
}
