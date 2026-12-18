import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/models/message_usage.dart';
import 'package:OmniChat/core/models/token_usage.dart';
import 'package:OmniChat/core/services/ai_team_evidence.dart';
import 'package:OmniChat/core/services/api/chat_stream_chunk.dart';

void main() {
  group('AiTeamStepAccumulator token usage', () {
    test('returns the terminal usage as the step usage', () {
      final acc = AiTeamStepAccumulator();
      acc.addChunk(
        ChatStreamChunk(content: 'draft', isDone: false, totalTokens: 0),
      );
      acc.addChunk(
        ChatStreamChunk(
          content: '',
          isDone: true,
          totalTokens: 420,
          usage: const TokenUsage(
            promptTokens: 300,
            completionTokens: 120,
            totalTokens: 420,
          ),
        ),
      );

      final out = acc.buildOutput(
        providerKey: 'openai',
        modelId: 'gpt-4o',
        label: 'Proposal 1',
      );

      expect(out.usage.promptTokens, 300);
      expect(out.usage.completionTokens, 120);
      expect(out.usage.totalTokens, 420);
    });

    test('falls back to the largest observed total without usage', () {
      final acc = AiTeamStepAccumulator();
      acc.addChunk(
        ChatStreamChunk(content: 'answer', isDone: true, totalTokens: 99),
      );

      final out = acc.buildOutput(
        providerKey: 'openai',
        modelId: 'gpt-4o',
        label: 'Proposal 1',
      );

      expect(out.usage.totalTokens, 99);
      expect(out.usage.promptTokens, 0);
      expect(out.usage.completionTokens, 0);
    });

    test('keeps the cumulative terminal total across tool rounds', () {
      final acc = AiTeamStepAccumulator();
      // Streaming snapshots may carry a smaller per-round total; the held
      // terminal is the only cumulative value the accumulator ever sees.
      acc.addChunk(
        ChatStreamChunk(
          content: 'draft',
          isDone: false,
          totalTokens: 50,
          usage: const TokenUsage(
            promptTokens: 40,
            completionTokens: 10,
            totalTokens: 50,
          ),
        ),
      );
      acc.addChunk(
        ChatStreamChunk(
          content: '',
          isDone: true,
          totalTokens: 250,
          usage: const TokenUsage(
            promptTokens: 200,
            completionTokens: 50,
            totalTokens: 250,
          ),
        ),
      );

      expect(acc.usage.totalTokens, 250);
      expect(acc.usage.promptTokens, 200);
    });

    test('prefers the cumulative chunk total over the last-round usage', () {
      final acc = AiTeamStepAccumulator();
      // The orchestrator's released terminal reports the run's cumulative
      // total in `totalTokens`, while `usage` carries the last round only
      // (tool rounds are held and never re-emitted).
      acc.addChunk(
        ChatStreamChunk(
          content: 'answer',
          isDone: true,
          totalTokens: 420,
          usage: const TokenUsage(
            promptTokens: 90,
            completionTokens: 30,
            totalTokens: 120,
          ),
        ),
      );

      final out = acc.buildOutput(
        providerKey: 'openai',
        modelId: 'gpt-4o',
        label: 'Proposal 1',
      );

      expect(out.usage.totalTokens, 420);
      expect(out.usage.promptTokens, 90);
    });

    test('drops usage from a discarded retry attempt', () {
      final acc = AiTeamStepAccumulator();
      acc.addChunk(
        ChatStreamChunk(
          content: 'partial',
          isDone: true,
          totalTokens: 80,
          usage: const TokenUsage(
            promptTokens: 60,
            completionTokens: 20,
            totalTokens: 80,
          ),
        ),
      );
      acc.addChunk(
        ChatStreamChunk(
          content: '',
          isDone: false,
          totalTokens: 0,
          errorKind: 'transient_retry',
        ),
      );

      expect(acc.usage.totalTokens, 0);
    });
  });

  group('AiTeamStepAccumulator message usage', () {
    test(
      'terminal aggregate replaces completed round usage (no double count)',
      () {
        final acc = AiTeamStepAccumulator();
        const roundOneUsage = TokenUsage(
          promptTokens: 100,
          completionTokens: 20,
          totalTokens: 120,
          messageUsage: MessageUsage(
            costKind: 'actual',
            costSource: 'openrouterUsage',
            costUsd: 0.01,
          ),
        );
        acc.addChunk(
          ChatStreamChunk(
            content: 'checking',
            isDone: false,
            totalTokens: 120,
            usage: roundOneUsage,
            toolCalls: [
              ToolCallInfo(
                id: 'c1',
                name: 'file_read',
                arguments: const {'path': 'a'},
              ),
            ],
          ),
        );
        acc.addChunk(
          ChatStreamChunk(
            content: '',
            isDone: false,
            totalTokens: 120,
            toolResults: [
              ToolResultInfo(
                id: 'c1',
                name: 'file_read',
                arguments: const {'path': 'a'},
                content: 'ok',
              ),
            ],
          ),
        );
        acc.addChunk(
          ChatStreamChunk(
            content: 'final',
            isDone: true,
            totalTokens: 300,
            usage: const TokenUsage(
              promptTokens: 200,
              completionTokens: 100,
              totalTokens: 300,
              messageUsage: MessageUsage(
                costKind: 'actual',
                costSource: 'openrouterUsage',
                costUsd: 0.03,
              ),
            ),
          ),
        );
        final out = acc.buildOutput(
          providerKey: 'openrouter',
          modelId: 'm',
          label: 'Proposal',
        );
        expect(out.usage.messageUsage?.costUsd, closeTo(0.03, 1e-12));
        expect(out.usage.totalTokens, 300);
      },
    );
  });

  group('aiTeamProposerTokens', () {
    AiTeamStepOutput step(TokenUsage usage) => AiTeamStepOutput(
      providerKey: 'openai',
      modelId: 'gpt-4o',
      label: 'Step',
      content: '',
      reasoning: '',
      uiToolCalls: const [],
      evidenceCalls: const [],
      usage: usage,
    );

    test('prefers totalTokens and falls back to prompt + completion', () {
      expect(
        aiTeamStepTokens(
          step(
            const TokenUsage(
              promptTokens: 10,
              completionTokens: 5,
              totalTokens: 15,
            ),
          ),
        ),
        15,
      );
      expect(
        aiTeamStepTokens(
          step(const TokenUsage(promptTokens: 10, completionTokens: 5)),
        ),
        15,
      );
    });

    test('sums every proposer/critic step', () {
      final total = aiTeamProposerTokens([
        step(const TokenUsage(totalTokens: 100)),
        step(const TokenUsage(promptTokens: 30, completionTokens: 20)),
        step(const TokenUsage(totalTokens: 7)),
      ]);
      expect(total, 157);
    });
  });
}
