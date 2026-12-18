import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/models/message_usage.dart';
import 'package:OmniChat/core/models/token_usage.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/agent/agent_loop.dart';
import 'package:OmniChat/core/services/agent/agent_orchestrator.dart';
import 'package:OmniChat/core/services/api/chat_stream_chunk.dart';

ProviderConfig _config() => ProviderConfig(
  id: 't',
  enabled: true,
  name: 't',
  apiKey: 'k',
  baseUrl: 'http://127.0.0.1:1',
  providerType: ProviderKind.openai,
  models: const ['m'],
);

ChatStreamChunk _toolCall() => ChatStreamChunk(
  content: '',
  isDone: false,
  totalTokens: 0,
  toolCalls: <ToolCallInfo>[
    ToolCallInfo(id: 'c1', name: 'file_read', arguments: const {'path': 'a'}),
  ],
);

void main() {
  group('AgentOrchestrator subagent usage (P1-4)', () {
    test(
      'normal terminal includes helper tokens in total but not prompt',
      () async {
        final chunks = await AgentOrchestrator()
            .run(
              config: _config(),
              modelId: 'm',
              requestId: 'u1',
              streamOutput: true,
              messages: const [
                {'role': 'user', 'content': 'hi'},
              ],
              subagentTokens: () => 50,
              onToolCall: (name, args, {String? toolCallId}) async => 'R',
              sendRound: (msgs) async => Stream<ChatStreamChunk>.fromIterable([
                ChatStreamChunk(
                  content: 'hello',
                  isDone: false,
                  totalTokens: 0,
                  usage: const TokenUsage(
                    promptTokens: 80,
                    completionTokens: 20,
                    totalTokens: 100,
                  ),
                ),
                ChatStreamChunk(
                  content: '',
                  isDone: true,
                  totalTokens: 0,
                  usage: const TokenUsage(
                    promptTokens: 80,
                    completionTokens: 20,
                    totalTokens: 100,
                  ),
                ),
              ]),
            )
            .toList();

        final terminal = chunks.last;
        expect(terminal.isDone, isTrue);
        expect(terminal.totalTokens, 150);
        expect(terminal.usage, isNotNull);
        expect(terminal.usage!.subagentTokens, 50);
        expect(terminal.usage!.promptTokens, 80);
        expect(terminal.usage!.completionTokens, 20);
        expect(terminal.usage!.totalTokens, 150);
      },
    );

    test(
      'early stop carries helper tokens on the synthesized terminal',
      () async {
        final chunks = await AgentOrchestrator()
            .run(
              config: _config(),
              modelId: 'm',
              requestId: 'u2',
              streamOutput: true,
              messages: const [
                {'role': 'user', 'content': 'read'},
              ],
              options: const AgentLoopOptions(maxSteps: 1),
              subagentTokens: () => 30,
              onToolCall: (name, args, {String? toolCallId}) async => 'R',
              sendRound: (msgs) async =>
                  Stream<ChatStreamChunk>.fromIterable([_toolCall()]),
            )
            .toList();

        final terminal = chunks.last;
        expect(terminal.isDone, isTrue);
        expect(terminal.softStopReason, 'max_steps');
        expect(terminal.totalTokens, 30);
        expect(terminal.usage, isNotNull);
        expect(terminal.usage!.subagentTokens, 30);
        expect(terminal.usage!.totalTokens, 30);
      },
    );

    test('two helper runs accumulate', () async {
      var helperTokens = 0;
      final chunks = await AgentOrchestrator()
          .run(
            config: _config(),
            modelId: 'm',
            requestId: 'u3',
            streamOutput: true,
            messages: const [
              {'role': 'user', 'content': 'read'},
            ],
            options: const AgentLoopOptions(maxSteps: 1),
            subagentTokens: () => helperTokens,
            onToolCall: (name, args, {String? toolCallId}) async {
              helperTokens += 20;
              return 'R';
            },
            sendRound: (msgs) async =>
                Stream<ChatStreamChunk>.fromIterable([_toolCall()]),
          )
          .toList();

      expect(helperTokens, 20);
      expect(chunks.last.totalTokens, 20);
      expect(chunks.last.usage!.subagentTokens, 20);
    });

    test('tool rounds accumulate round MessageUsage per round', () async {
      var round = 0;
      final chunks = await AgentOrchestrator()
          .run(
            config: _config(),
            modelId: 'm',
            requestId: 'u4',
            streamOutput: true,
            messages: const [
              {'role': 'user', 'content': 'read'},
            ],
            onToolCall: (name, args, {String? toolCallId}) async => 'R',
            sendRound: (msgs) async {
              round++;
              if (round == 1) {
                return Stream<ChatStreamChunk>.fromIterable([
                  _toolCall(),
                  ChatStreamChunk(
                    content: '',
                    isDone: true,
                    totalTokens: 100,
                    usage: const TokenUsage(
                      promptTokens: 80,
                      completionTokens: 20,
                      totalTokens: 100,
                      messageUsage: MessageUsage(
                        costKind: 'providerEstimate',
                        costSource: 'tokenrouterPricing',
                        costUsd: 0.01,
                        estimated: true,
                      ),
                    ),
                  ),
                ]);
              }
              return Stream<ChatStreamChunk>.fromIterable([
                ChatStreamChunk(
                  content: 'done',
                  isDone: false,
                  totalTokens: 150,
                ),
                ChatStreamChunk(
                  content: '',
                  isDone: true,
                  totalTokens: 150,
                  usage: const TokenUsage(
                    promptTokens: 120,
                    completionTokens: 30,
                    totalTokens: 150,
                    messageUsage: MessageUsage(
                      costKind: 'providerEstimate',
                      costSource: 'tokenrouterPricing',
                      costUsd: 0.02,
                      estimated: true,
                    ),
                  ),
                ),
              ]);
            },
          )
          .toList();

      final terminal = chunks.last;
      expect(terminal.isDone, isTrue);
      expect(terminal.totalTokens, 250);
      final usage = terminal.usage!.messageUsage!;
      expect(usage.costKind, 'providerEstimate');
      expect(usage.costUsd, closeTo(0.03, 1e-12));
    });

    test('early stop keeps completed round MessageUsage', () async {
      final chunks = await AgentOrchestrator()
          .run(
            config: _config(),
            modelId: 'm',
            requestId: 'u5',
            streamOutput: true,
            messages: const [
              {'role': 'user', 'content': 'read'},
            ],
            options: const AgentLoopOptions(maxSteps: 1),
            onToolCall: (name, args, {String? toolCallId}) async => 'R',
            sendRound: (msgs) async => Stream<ChatStreamChunk>.fromIterable([
              _toolCall(),
              ChatStreamChunk(
                content: '',
                isDone: true,
                totalTokens: 100,
                usage: const TokenUsage(
                  promptTokens: 80,
                  completionTokens: 20,
                  totalTokens: 100,
                  messageUsage: MessageUsage(
                    costKind: 'actual',
                    costSource: 'openrouterUsage',
                    costUsd: 0.01,
                  ),
                ),
              ),
            ]),
          )
          .toList();

      final terminal = chunks.last;
      expect(terminal.softStopReason, 'max_steps');
      expect(terminal.usage, isNotNull);
      expect(terminal.usage!.messageUsage?.costKind, 'actual');
      expect(terminal.usage!.messageUsage?.costUsd, closeTo(0.01, 1e-12));
    });

    test('L1 retry resets the in-flight round usage only', () async {
      final chunks = await AgentOrchestrator()
          .run(
            config: _config(),
            modelId: 'm',
            requestId: 'u6',
            streamOutput: true,
            messages: const [
              {'role': 'user', 'content': 'hi'},
            ],
            sendRound: (msgs) async => Stream<ChatStreamChunk>.fromIterable([
              ChatStreamChunk(
                content: 'partial',
                isDone: false,
                totalTokens: 50,
                usage: const TokenUsage(
                  promptTokens: 40,
                  completionTokens: 10,
                  totalTokens: 50,
                  messageUsage: MessageUsage(
                    costKind: 'providerEstimate',
                    costUsd: 0.01,
                    estimated: true,
                  ),
                ),
              ),
              ChatStreamChunk(
                content: '',
                isDone: false,
                totalTokens: 0,
                errorKind: 'transient_retry',
              ),
              ChatStreamChunk(
                content: 'final',
                isDone: false,
                totalTokens: 80,
                usage: const TokenUsage(
                  promptTokens: 60,
                  completionTokens: 20,
                  totalTokens: 80,
                  messageUsage: MessageUsage(
                    costKind: 'providerEstimate',
                    costUsd: 0.02,
                    estimated: true,
                  ),
                ),
              ),
              ChatStreamChunk(content: '', isDone: true, totalTokens: 80),
            ]),
          )
          .toList();

      final usage = chunks.last.usage!.messageUsage!;
      expect(usage.costUsd, closeTo(0.02, 1e-12));
    });
  });
}
