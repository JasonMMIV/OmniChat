import '../../models/chat_message.dart';
import '../chat/compression/context_projection.dart';
import 'pricing_types.dart';

/// Derived conversation-level cost summary. Never persisted and never
/// re-prices historical messages: it only aggregates stored usage snapshots
/// from the currently selected version of each assistant message.
class ConversationCostSummary {
  const ConversationCostSummary({
    this.actualUsd = 0,
    this.customEstimateUsd = 0,
    this.providerEstimateUsd = 0,
    this.referenceEstimateUsd = 0,
    this.goAllowanceUsd = 0,
    this.goListUsd = 0,
    this.byokFeeUsd = 0,
    this.actualCount = 0,
    this.customEstimateCount = 0,
    this.providerEstimateCount = 0,
    this.referenceEstimateCount = 0,
    this.goAllowanceCount = 0,
    this.goListCount = 0,
    this.byokFeeCount = 0,
    this.unknownCount = 0,
    this.unpricedCount = 0,
    this.pricedCount = 0,
    this.legacyMissingCount = 0,
  });

  final double actualUsd;
  final double customEstimateUsd;
  final double providerEstimateUsd;
  final double referenceEstimateUsd;
  final double goAllowanceUsd;
  final double goListUsd;
  final double byokFeeUsd;

  final int actualCount;
  final int customEstimateCount;
  final int providerEstimateCount;
  final int referenceEstimateCount;
  final int goAllowanceCount;
  final int goListCount;
  final int byokFeeCount;
  final int unknownCount;
  final int unpricedCount;
  final int pricedCount;
  final int legacyMissingCount;

  double get estimatedUsd =>
      customEstimateUsd + providerEstimateUsd + referenceEstimateUsd;

  double get knownUsd => actualUsd + estimatedUsd;

  bool get hasEstimate =>
      customEstimateCount > 0 ||
      providerEstimateCount > 0 ||
      referenceEstimateCount > 0;

  bool get hasUnknown => unknownCount + unpricedCount > 0;

  bool get hasByok => byokFeeCount > 0;

  bool get hasGo => goAllowanceCount > 0 || goListCount > 0;

  bool get hasAnyUsd => knownUsd > 0;

  bool get isComplete => !hasUnknown && !hasByok;

  bool get hasUsdPricedMessages =>
      actualCount > 0 ||
      customEstimateCount > 0 ||
      providerEstimateCount > 0 ||
      referenceEstimateCount > 0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ConversationCostSummary &&
          other.actualUsd == actualUsd &&
          other.customEstimateUsd == customEstimateUsd &&
          other.providerEstimateUsd == providerEstimateUsd &&
          other.referenceEstimateUsd == referenceEstimateUsd &&
          other.goAllowanceUsd == goAllowanceUsd &&
          other.goListUsd == goListUsd &&
          other.byokFeeUsd == byokFeeUsd &&
          other.actualCount == actualCount &&
          other.customEstimateCount == customEstimateCount &&
          other.providerEstimateCount == providerEstimateCount &&
          other.referenceEstimateCount == referenceEstimateCount &&
          other.goAllowanceCount == goAllowanceCount &&
          other.goListCount == goListCount &&
          other.byokFeeCount == byokFeeCount &&
          other.unknownCount == unknownCount &&
          other.unpricedCount == unpricedCount &&
          other.pricedCount == pricedCount &&
          other.legacyMissingCount == legacyMissingCount;

  @override
  int get hashCode => Object.hash(
    actualUsd,
    customEstimateUsd,
    providerEstimateUsd,
    referenceEstimateUsd,
    goAllowanceUsd,
    goListUsd,
    byokFeeUsd,
    actualCount,
    customEstimateCount,
    providerEstimateCount,
    referenceEstimateCount,
    goAllowanceCount,
    goListCount,
    byokFeeCount,
    unknownCount,
    unpricedCount,
    pricedCount,
    legacyMissingCount,
  );
}

/// Aggregate [messages] (effective versions only) into a conversation summary.
/// Returns null when there is no assistant message with usage/reply data.
ConversationCostSummary? summarizeConversationCost(
  List<ChatMessage> messages, [
  Map<String, int>? versionSelections,
]) {
  final collapsed = collapseMessageVersions(
    messages,
    versionSelections ?? const <String, int>{},
  );

  var actualUsd = 0.0;
  var customEstimateUsd = 0.0;
  var providerEstimateUsd = 0.0;
  var referenceEstimateUsd = 0.0;
  var goAllowanceUsd = 0.0;
  var goListUsd = 0.0;
  var byokFeeUsd = 0.0;
  var actualCount = 0;
  var customEstimateCount = 0;
  var providerEstimateCount = 0;
  var referenceEstimateCount = 0;
  var goAllowanceCount = 0;
  var goListCount = 0;
  var byokFeeCount = 0;
  var unknownCount = 0;
  var unpricedCount = 0;
  var pricedCount = 0;
  var legacyMissingCount = 0;
  var classified = 0;

  for (final message in collapsed) {
    if (message.role != 'assistant') continue;
    if (message.isStreaming) continue;

    final usage = message.usageMeta;
    if (usage == null) {
      final hasLegacyTokens =
          message.promptTokens != null ||
          message.completionTokens != null ||
          message.cachedTokens != null ||
          message.totalTokens != null;
      final hasContent =
          message.content.trim().isNotEmpty ||
          (message.reasoningText ?? '').trim().isNotEmpty;
      if (hasLegacyTokens || hasContent) {
        classified++;
        unpricedCount++;
      }
      continue;
    }

    classified++;
    final kind = usage.costKind;
    if (kind != null) {
      switch (kind) {
        case CostKind.actual:
          final amount = usage.costUsd;
          if (amount == null) {
            unknownCount++;
          } else {
            actualUsd += amount;
            actualCount++;
            pricedCount++;
          }
          break;
        case CostKind.customEstimate:
          final amount = usage.costUsd;
          if (amount == null) {
            unknownCount++;
          } else {
            customEstimateUsd += amount;
            customEstimateCount++;
            pricedCount++;
          }
          break;
        case CostKind.providerEstimate:
          final amount = usage.costUsd;
          if (amount == null) {
            unknownCount++;
          } else {
            providerEstimateUsd += amount;
            providerEstimateCount++;
            pricedCount++;
          }
          break;
        case CostKind.referenceEstimate:
          final amount = usage.costUsd;
          if (amount == null) {
            unknownCount++;
          } else {
            referenceEstimateUsd += amount;
            referenceEstimateCount++;
            pricedCount++;
          }
          break;
        case CostKind.byokFee:
          final amount = usage.costUsd;
          if (amount == null) {
            unknownCount++;
          } else {
            byokFeeUsd += amount;
            byokFeeCount++;
          }
          break;
        case CostKind.unknown:
          unknownCount++;
          if (usage.costUnavailableReason ==
              CostUnavailableReason.legacyMissingUsage) {
            legacyMissingCount++;
          }
          break;
        default:
          unknownCount++;
      }
      continue;
    }

    // Legacy OpenCode payloads (costKind == null).
    final billing = (usage.billingSource ?? '').toLowerCase();
    if (billing == 'free') {
      actualCount++;
      pricedCount++;
      continue;
    }
    if (billing == 'go' || billing == 'go-plus') {
      final allowance = usage.allowanceUsd;
      if (allowance != null && allowance > 0) {
        goAllowanceUsd += allowance;
        goAllowanceCount++;
        continue;
      }
      final list = usage.listCostUsd;
      if (list != null) {
        goListUsd += list;
        goListCount++;
        continue;
      }
      final charged = usage.costUsd;
      if (charged != null && charged > 0) {
        if (usage.estimated) {
          providerEstimateUsd += charged;
          providerEstimateCount++;
        } else {
          actualUsd += charged;
          actualCount++;
        }
        pricedCount++;
      } else {
        unknownCount++;
      }
      continue;
    }
    final amount = usage.costUsd ?? usage.listCostUsd;
    if (amount != null) {
      if (usage.estimated) {
        providerEstimateUsd += amount;
        providerEstimateCount++;
      } else {
        actualUsd += amount;
        actualCount++;
      }
      pricedCount++;
    } else {
      unknownCount++;
    }
  }

  if (classified == 0) return null;
  return ConversationCostSummary(
    actualUsd: actualUsd,
    customEstimateUsd: customEstimateUsd,
    providerEstimateUsd: providerEstimateUsd,
    referenceEstimateUsd: referenceEstimateUsd,
    goAllowanceUsd: goAllowanceUsd,
    goListUsd: goListUsd,
    byokFeeUsd: byokFeeUsd,
    actualCount: actualCount,
    customEstimateCount: customEstimateCount,
    providerEstimateCount: providerEstimateCount,
    referenceEstimateCount: referenceEstimateCount,
    goAllowanceCount: goAllowanceCount,
    goListCount: goListCount,
    byokFeeCount: byokFeeCount,
    unknownCount: unknownCount,
    unpricedCount: unpricedCount,
    pricedCount: pricedCount,
    legacyMissingCount: legacyMissingCount,
  );
}
