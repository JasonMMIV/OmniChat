import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/models/chat_message.dart';
import 'package:OmniChat/core/models/message_usage.dart';
import 'package:OmniChat/core/services/pricing/conversation_cost_summary.dart';
import 'package:OmniChat/core/services/pricing/pricing_types.dart';

ChatMessage _message(
  String id, {
  String role = 'assistant',
  MessageUsage? usage,
  String? groupId,
  int version = 0,
  bool isStreaming = false,
  String content = 'hello',
  int? promptTokens,
}) {
  return ChatMessage(
    id: id,
    role: role,
    content: content,
    conversationId: 'c1',
    groupId: groupId ?? id,
    version: version,
    isStreaming: isStreaming,
    promptTokens: promptTokens,
    usageMetaJson: usage == null ? null : jsonEncode(usage.toJson()),
  );
}

void main() {
  test('returns null for empty or assistant-free conversations', () {
    expect(summarizeConversationCost(const <ChatMessage>[]), isNull);
    expect(
      summarizeConversationCost(<ChatMessage>[_message('u1', role: 'user')]),
      isNull,
    );
  });

  test('aggregates actual, estimates, unknown, byok, and go separately', () {
    final summary = summarizeConversationCost(<ChatMessage>[
      _message(
        'a1',
        usage: const MessageUsage(
          costKind: CostKind.actual,
          costSource: CostSource.openrouterUsage,
          costUsd: 0.01,
        ),
      ),
      _message(
        'a2',
        usage: const MessageUsage(
          costKind: CostKind.customEstimate,
          costUsd: 0.02,
          estimated: true,
        ),
      ),
      _message(
        'a3',
        usage: const MessageUsage(
          costKind: CostKind.providerEstimate,
          costUsd: 0.03,
          estimated: true,
        ),
      ),
      _message(
        'a4',
        usage: const MessageUsage(
          costKind: CostKind.referenceEstimate,
          costUsd: 0.04,
          estimated: true,
        ),
      ),
      _message(
        'a5',
        usage: const MessageUsage(costKind: CostKind.byokFee, costUsd: 0.001),
      ),
      _message(
        'a6',
        usage: const MessageUsage(
          costKind: CostKind.unknown,
          costUnavailableReason: CostUnavailableReason.missingPrice,
        ),
      ),
      _message(
        'a7',
        usage: const MessageUsage(
          costUsd: 0.005,
          allowanceUsd: 0.007,
          billingSource: 'go',
        ),
      ),
      _message(
        'a8',
        usage: const MessageUsage(costUsd: 0, billingSource: 'free'),
      ),
    ]);

    expect(summary, isNotNull);
    expect(summary!.actualUsd, closeTo(0.01, 1e-12));
    expect(summary.actualCount, 2); // actual + legacy free
    expect(summary.customEstimateUsd, closeTo(0.02, 1e-12));
    expect(summary.providerEstimateUsd, closeTo(0.03, 1e-12));
    expect(summary.referenceEstimateUsd, closeTo(0.04, 1e-12));
    expect(summary.byokFeeUsd, closeTo(0.001, 1e-12));
    expect(summary.unknownCount, 1);
    expect(summary.goAllowanceUsd, closeTo(0.007, 1e-12));
    expect(summary.hasEstimate, isTrue);
    expect(summary.hasUnknown, isTrue);
    expect(summary.hasByok, isTrue);
    expect(summary.isComplete, isFalse);
  });

  test('uses only the selected version and excludes streaming messages', () {
    final summary = summarizeConversationCost(
      <ChatMessage>[
        _message(
          'a-old',
          groupId: 'g1',
          version: 0,
          usage: const MessageUsage(costKind: CostKind.actual, costUsd: 10),
        ),
        _message(
          'a-new',
          groupId: 'g1',
          version: 1,
          usage: const MessageUsage(costKind: CostKind.actual, costUsd: 0.01),
        ),
        _message(
          'a-stream',
          usage: const MessageUsage(costKind: CostKind.actual, costUsd: 5),
          isStreaming: true,
        ),
      ],
      const <String, int>{'g1': 1},
    );
    expect(summary, isNotNull);
    expect(summary!.actualUsd, closeTo(0.01, 1e-12));
    expect(summary.actualCount, 1);
  });

  test('legacy messages without usage count as unpriced, not free', () {
    final summary = summarizeConversationCost(<ChatMessage>[
      _message('a1', promptTokens: 12, content: 'legacy'),
    ]);
    expect(summary, isNotNull);
    expect(summary!.unpricedCount, 1);
    expect(summary.hasUnknown, isTrue);
    expect(summary.hasUsdPricedMessages, isFalse);
  });
}
