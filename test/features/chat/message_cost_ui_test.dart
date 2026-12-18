import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/models/chat_message.dart';
import 'package:OmniChat/core/models/message_usage.dart';
import 'package:OmniChat/core/services/pricing/pricing_types.dart';
import 'package:OmniChat/features/chat/widgets/message_stats_text.dart';
import 'package:OmniChat/features/chat/widgets/message_usage_resolver.dart';
import 'package:OmniChat/features/chat/widgets/message_usage_sheet.dart';
import 'package:OmniChat/l10n/app_localizations.dart';
import 'package:OmniChat/utils/usd_format.dart';

Future<void> _pumpSheet(WidgetTester tester, MessageUsage usage) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(body: MessageUsageSheet(usage: usage)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('new costKind stats summaries', () {
    String? summary(MessageUsage usage) => buildUsageSummary(
      usage,
      freeLabel: 'Free',
      allowanceLabel: 'Go allowance',
      listPriceLabel: 'List price',
    );

    test('actual and byokFee show only the compact amount', () {
      expect(
        summary(
          const MessageUsage(
            costKind: 'actual',
            costSource: 'openrouterUsage',
            costUsd: 0.0041,
          ),
        ),
        r'$0.0041',
      );
      expect(
        summary(const MessageUsage(costKind: 'byokFee', costUsd: 0.001)),
        r'$0.001',
      );
    });

    test('all estimate kinds show the approximation prefix', () {
      for (final kind in const <String>[
        'customEstimate',
        'providerEstimate',
        'referenceEstimate',
      ]) {
        expect(summary(MessageUsage(costKind: kind, costUsd: 0.01)), r'≈$0.01');
      }
    });

    test('unknown never renders a fake zero amount', () {
      expect(
        summary(
          const MessageUsage(
            costKind: 'unknown',
            costUnavailableReason: 'missingPrice',
          ),
        ),
        isNull,
      );
    });
  });

  test('resolveMessageUsage falls back for legacy token-only messages', () {
    final legacy = ChatMessage(
      id: 'm1',
      role: 'assistant',
      content: 'hello',
      conversationId: 'c1',
      promptTokens: 12,
      completionTokens: 4,
      totalTokens: 16,
    );
    final resolved = resolveMessageUsage(legacy);
    expect(resolved, isNotNull);
    expect(resolved!.costKind, CostKind.unknown);
    expect(
      resolved.costUnavailableReason,
      CostUnavailableReason.legacyMissingUsage,
    );
    expect(resolved.inputTokens, 12);
    expect(legacy.usageMetaJson, isNull);

    final cachedLegacy = ChatMessage(
      id: 'm3',
      role: 'assistant',
      content: 'hello',
      conversationId: 'c1',
      promptTokens: 12,
      cachedTokens: 4,
      completionTokens: 3,
    );
    final cachedResolved = resolveMessageUsage(cachedLegacy)!;
    expect(cachedResolved.inputTokens, 8);
    expect(cachedResolved.cacheReadTokens, 4);

    final noData = ChatMessage(
      id: 'm2',
      role: 'assistant',
      content: 'hello',
      conversationId: 'c1',
    );
    expect(resolveMessageUsage(noData), isNull);
  });

  testWidgets('sheet renders provider estimate provenance and disclaimer', (
    tester,
  ) async {
    await _pumpSheet(
      tester,
      const MessageUsage(
        costKind: CostKind.providerEstimate,
        costSource: CostSource.tokenrouterPricing,
        costUsd: 0.00123,
        estimated: true,
        priceFetchedAt: '2026-12-18T04:20:35.000Z',
        cacheWriteTokens: 7,
      ),
    );
    expect(find.text('Provider price estimate'), findsOneWidget);
    expect(find.text(r'≈$0.00123'), findsOneWidget);
    expect(find.text('TokenRouter'), findsOneWidget);
    expect(find.text('2026-12-18'), findsOneWidget);
    expect(find.text('Cache write'), findsOneWidget);
    expect(
      find.text(
        'Token estimate only; platform fees, per-request charges, tools, search and media are excluded.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('sheet renders BYOK fee note without treating it as total', (
    tester,
  ) async {
    await _pumpSheet(
      tester,
      const MessageUsage(
        costKind: CostKind.byokFee,
        costSource: CostSource.openrouterUsage,
        costUsd: 0.001,
      ),
    );
    expect(find.text('OpenRouter fee (BYOK)'), findsOneWidget);
    expect(find.text(r'$0.001'), findsOneWidget);
    expect(
      find.text('Upstream model usage is billed separately by your provider.'),
      findsWidgets,
    );
  });

  testWidgets('sheet renders unknown reasons and legacy fallback', (
    tester,
  ) async {
    await _pumpSheet(
      tester,
      const MessageUsage(
        costKind: CostKind.unknown,
        costUnavailableReason: CostUnavailableReason.oauthSubscription,
      ),
    );
    expect(find.text('Not available'), findsOneWidget);
    expect(
      find.text(
        'OAuth subscription endpoints do not use per-token official pricing',
      ),
      findsOneWidget,
    );
    expect(find.textContaining(r'$0'), findsNothing);
  });

  testWidgets('sheet renders legacy missing usage reason', (tester) async {
    final legacy = resolveMessageUsage(
      ChatMessage(
        id: 'm1',
        role: 'assistant',
        content: 'hello',
        conversationId: 'c1',
        promptTokens: 12,
        completionTokens: 4,
      ),
    );
    await _pumpSheet(tester, legacy!);
    expect(find.text('This message has no usage/cost record'), findsOneWidget);
    expect(find.textContaining(r'$0'), findsNothing);
  });

  test('formatPricePerMtok avoids scientific notation', () {
    expect(formatPricePerMtok(0), '0');
    expect(formatPricePerMtok(2.5), '2.5');
    expect(formatPricePerMtok(0.00005), '0.00005');
    expect(formatPricePerMtok(0.000000125), '0.000000125');
    expect(formatPricePerMtok(null), '');
  });

  test('MessageUsage round-trips new provenance fields', () {
    const usage = MessageUsage(
      costKind: CostKind.referenceEstimate,
      costSource: CostSource.modelsDev,
      costUsd: 0.002,
      estimated: true,
      priceModelId: 'gpt-x',
      priceFetchedAt: '2026-12-18',
      inputTokens: 100,
      cacheWriteTokens: 5,
    );
    final restored = MessageUsage.tryParse(jsonEncode(usage.toJson()));
    expect(restored!.costKind, CostKind.referenceEstimate);
    expect(restored.costSource, CostSource.modelsDev);
    expect(restored.priceModelId, 'gpt-x');
    expect(restored.cacheWriteTokens, 5);
    expect(restored.isEmpty, isFalse);

    final unknown = MessageUsage.tryParse(
      jsonEncode(
        const MessageUsage(
          costKind: CostKind.unknown,
          costUnavailableReason: CostUnavailableReason.vertexAI,
        ).toJson(),
      ),
    );
    expect(unknown, isNotNull);
    expect(unknown!.costUnavailableReason, CostUnavailableReason.vertexAI);

    final futureKind = MessageUsage.tryParse(
      jsonEncode(<String, dynamic>{
        'costKind': 'futureKind',
        'costUsd': 0.01,
        'inputTokens': 10,
      }),
    );
    expect(futureKind, isNotNull);
    expect(futureKind!.costKind, CostKind.unknown);
    expect(
      futureKind.costUnavailableReason,
      CostUnavailableReason.missingPrice,
    );
  });
}
