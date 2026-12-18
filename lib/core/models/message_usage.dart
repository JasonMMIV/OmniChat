import 'dart:convert';

import '../services/pricing/pricing_types.dart';

/// Token and cost telemetry for one message (or one API round).
///
/// Legacy OpenCode payloads keep `costKind == null` and are interpreted by
/// `billingSource` / `estimated` exactly as before. New provider-agnostic
/// payloads always set [costKind] (including `unknown`) and may carry
/// provenance (`costSource`, `costUnavailableReason`, `priceModelId`,
/// `priceFetchedAt`).
class MessageUsage {
  const MessageUsage({
    this.costUsd,
    this.listCostUsd,
    this.allowanceUsd,
    this.billingSource,
    this.estimated = false,
    this.costKind,
    this.costSource,
    this.costUnavailableReason,
    this.priceModelId,
    this.priceFetchedAt,
    this.inputTokens = 0,
    this.outputTokens = 0,
    this.reasoningTokens = 0,
    this.cacheReadTokens = 0,
    this.cacheWriteTokens = 0,
    this.cacheWrite5mTokens = 0,
    this.cacheWrite1hTokens = 0,
  });

  /// Primary USD amount. Meaning depends on [costKind]/[costSource]:
  /// actual charge, estimate, or (for legacy OpenCode) the historical field.
  final double? costUsd;

  /// OpenCode Go list price (legacy).
  final double? listCostUsd;

  /// OpenCode Go allowance consumption (legacy).
  final double? allowanceUsd;

  /// Legacy OpenCode billing source: `free`, `balance`, `go`, `go-plus`,
  /// `byok`, or null.
  final String? billingSource;

  /// True when [costUsd] is an estimate (legacy and new estimates).
  final bool estimated;

  /// `actual`, `providerEstimate`, `customEstimate`, `referenceEstimate`,
  /// `byokFee`, `unknown`, or null for legacy OpenCode payloads.
  final String? costKind;

  /// `openrouterUsage`, `openrouterModels`, `tokenrouterPricing`, `modelsDev`,
  /// `customOverride`, `opencodeUsage`, or `mixed`.
  final String? costSource;

  /// Reason code when [costKind] == `unknown`.
  final String? costUnavailableReason;

  /// Upstream model id used for the price lookup.
  final String? priceModelId;

  /// ISO-8601 price snapshot date (not the charge timestamp).
  final String? priceFetchedAt;

  /// Uncached input tokens for new payloads; legacy OpenCode input tokens.
  final int inputTokens;
  final int outputTokens;
  final int reasoningTokens;
  final int cacheReadTokens;

  /// Generic cache-write bucket (no TTL split).
  final int cacheWriteTokens;
  final int cacheWrite5mTokens;
  final int cacheWrite1hTokens;

  bool get hasCost =>
      costUsd != null || listCostUsd != null || allowanceUsd != null;

  bool get hasTokenUsage =>
      inputTokens > 0 ||
      outputTokens > 0 ||
      reasoningTokens > 0 ||
      cacheReadTokens > 0 ||
      cacheWriteTokens > 0 ||
      cacheWrite5mTokens > 0 ||
      cacheWrite1hTokens > 0;

  int get totalInputTokens =>
      inputTokens +
      cacheReadTokens +
      cacheWriteTokens +
      cacheWrite5mTokens +
      cacheWrite1hTokens;

  bool get isEmpty =>
      !hasCost &&
      billingSource == null &&
      costKind == null &&
      costSource == null &&
      costUnavailableReason == null &&
      priceModelId == null &&
      priceFetchedAt == null &&
      !hasTokenUsage;

  factory MessageUsage.unknown({
    String reason = CostUnavailableReason.incompleteUsage,
    String? costSource,
    int inputTokens = 0,
    int outputTokens = 0,
    int reasoningTokens = 0,
    int cacheReadTokens = 0,
    int cacheWriteTokens = 0,
    int cacheWrite5mTokens = 0,
    int cacheWrite1hTokens = 0,
  }) => MessageUsage(
    costKind: CostKind.unknown,
    costSource: costSource,
    costUnavailableReason: reason,
    estimated: false,
    inputTokens: inputTokens,
    outputTokens: outputTokens,
    reasoningTokens: reasoningTokens,
    cacheReadTokens: cacheReadTokens,
    cacheWriteTokens: cacheWriteTokens,
    cacheWrite5mTokens: cacheWrite5mTokens,
    cacheWrite1hTokens: cacheWrite1hTokens,
  );

  /// Transient fallback for pre-upgrade assistant messages that only have the
  /// legacy integer token columns (never persisted back to storage).
  static MessageUsage? legacyFromMessage(dynamic message) {
    if (message == null) return null;
    try {
      final int? prompt = message.promptTokens as int?;
      final int? completion = message.completionTokens as int?;
      final int? cached = message.cachedTokens as int?;
      final int? total = message.totalTokens as int?;
      if (prompt == null &&
          completion == null &&
          cached == null &&
          total == null) {
        return null;
      }
      final legacyCached = cached != null && cached > 0 ? cached : 0;
      var legacyInput = prompt != null && prompt > 0 ? prompt : 0;
      if (legacyInput > 0 && legacyCached > 0) {
        legacyInput = legacyInput > legacyCached
            ? legacyInput - legacyCached
            : 0;
      }
      return MessageUsage(
        costKind: CostKind.unknown,
        costUnavailableReason: CostUnavailableReason.legacyMissingUsage,
        inputTokens: legacyInput,
        outputTokens: completion != null && completion > 0 ? completion : 0,
        cacheReadTokens: legacyCached,
      );
    } catch (_) {
      return null;
    }
  }

  /// Preserve token buckets but drop any amount/provenance into unknown.
  MessageUsage asUnknown(String reason) => MessageUsage(
    costKind: CostKind.unknown,
    costUnavailableReason: reason,
    estimated: false,
    inputTokens: inputTokens,
    outputTokens: outputTokens,
    reasoningTokens: reasoningTokens,
    cacheReadTokens: cacheReadTokens,
    cacheWriteTokens: cacheWriteTokens,
    cacheWrite5mTokens: cacheWrite5mTokens,
    cacheWrite1hTokens: cacheWrite1hTokens,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'costUsd': costUsd,
    'listCostUsd': listCostUsd,
    'allowanceUsd': allowanceUsd,
    'billingSource': billingSource,
    'estimated': estimated,
    if (costKind != null) 'costKind': costKind,
    if (costSource != null) 'costSource': costSource,
    if (costUnavailableReason != null)
      'costUnavailableReason': costUnavailableReason,
    if (priceModelId != null && priceModelId!.isNotEmpty)
      'priceModelId': priceModelId,
    if (priceFetchedAt != null && priceFetchedAt!.isNotEmpty)
      'priceFetchedAt': priceFetchedAt,
    'inputTokens': inputTokens,
    'outputTokens': outputTokens,
    'reasoningTokens': reasoningTokens,
    'cacheReadTokens': cacheReadTokens,
    if (cacheWriteTokens != 0) 'cacheWriteTokens': cacheWriteTokens,
    'cacheWrite5mTokens': cacheWrite5mTokens,
    'cacheWrite1hTokens': cacheWrite1hTokens,
  };

  factory MessageUsage.fromJson(Map<String, dynamic> json) {
    final rawKind = json['costKind'];
    final parsedKind = CostKind.tryParse(rawKind);
    final invalidKind =
        parsedKind == null &&
        rawKind != null &&
        rawKind.toString().trim().isNotEmpty;
    final parsedReason = CostUnavailableReason.tryParse(
      json['costUnavailableReason'],
    );
    return MessageUsage(
      costUsd: _asDouble(json['costUsd'] ?? json['cost']),
      listCostUsd: _asDouble(json['listCostUsd'] ?? json['list_cost']),
      allowanceUsd: _asDouble(json['allowanceUsd'] ?? json['allowance']),
      billingSource: _asString(json['billingSource'] ?? json['billing_source']),
      estimated: json['estimated'] == true,
      costKind: parsedKind ?? (invalidKind ? CostKind.unknown : null),
      costSource: CostSource.tryParse(json['costSource']),
      costUnavailableReason:
          parsedReason ??
          (invalidKind ? CostUnavailableReason.missingPrice : null),
      priceModelId: _asString(json['priceModelId']),
      priceFetchedAt: _asString(json['priceFetchedAt']),
      inputTokens: _asInt(json['inputTokens'] ?? json['input']),
      outputTokens: _asInt(json['outputTokens'] ?? json['output']),
      reasoningTokens: _asInt(json['reasoningTokens'] ?? json['reasoning']),
      cacheReadTokens: _asInt(json['cacheReadTokens'] ?? json['cache_read']),
      cacheWriteTokens: _asInt(
        json['cacheWriteTokens'] ??
            json['cache_write_tokens'] ??
            json['cache_write'],
      ),
      cacheWrite5mTokens: _asInt(
        json['cacheWrite5mTokens'] ?? json['cache_write_5m'],
      ),
      cacheWrite1hTokens: _asInt(
        json['cacheWrite1hTokens'] ?? json['cache_write_1h'],
      ),
    );
  }

  static MessageUsage? tryParse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final usage = MessageUsage.fromJson(decoded.cast<String, dynamic>());
        return usage.isEmpty ? null : usage;
      }
    } catch (_) {
      // A malformed sidecar must not make the message unreadable.
    }
    return null;
  }

  /// Returns null when the response has no OpenCode-specific usage block.
  /// A top-level generic `usage.cost` is intentionally ignored.
  static MessageUsage? tryParseOpenCode(Map? usage) {
    if (usage == null) return null;
    final openCode = usage['opencode'];
    if (openCode is! Map) return null;
    final rawTokens = openCode['tokens'];
    final tokens = rawTokens is Map ? rawTokens : const <dynamic, dynamic>{};
    final parsed = MessageUsage(
      costUsd: _asDouble(usage['cost']),
      listCostUsd: _asDouble(openCode['list_cost']),
      allowanceUsd: _asDouble(openCode['allowance']),
      billingSource: _asString(openCode['billing_source']),
      estimated: openCode['estimated'] == true,
      inputTokens: _asInt(tokens['input']),
      outputTokens: _asInt(tokens['output']),
      reasoningTokens: _asInt(tokens['reasoning']),
      cacheReadTokens: _asInt(tokens['cache_read']),
      cacheWrite5mTokens: _asInt(tokens['cache_write_5m']),
      cacheWrite1hTokens: _asInt(tokens['cache_write_1h']),
    );
    return parsed.isEmpty ? null : parsed;
  }

  /// Streaming snapshot merge: per-bucket max, non-destructive provenance.
  static MessageUsage? mergeSnapshot(MessageUsage? a, MessageUsage? b) {
    if (a == null) return b;
    if (b == null) return a;
    int maxInt(int x, int y) => x > y ? x : y;
    final tokens = _TokenTotals(
      input: maxInt(a.inputTokens, b.inputTokens),
      output: maxInt(a.outputTokens, b.outputTokens),
      reasoning: maxInt(a.reasoningTokens, b.reasoningTokens),
      cacheRead: maxInt(a.cacheReadTokens, b.cacheReadTokens),
      cacheWrite: maxInt(a.cacheWriteTokens, b.cacheWriteTokens),
      cacheWrite5m: maxInt(a.cacheWrite5mTokens, b.cacheWrite5mTokens),
      cacheWrite1h: maxInt(a.cacheWrite1hTokens, b.cacheWrite1hTokens),
    );

    if (a.costKind == null && b.costKind == null) {
      return MessageUsage(
        costUsd: b.costUsd ?? a.costUsd,
        listCostUsd: b.listCostUsd ?? a.listCostUsd,
        allowanceUsd: b.allowanceUsd ?? a.allowanceUsd,
        billingSource: b.billingSource ?? a.billingSource,
        estimated: a.estimated || b.estimated,
        costKind: null,
        priceModelId: b.priceModelId ?? a.priceModelId,
        priceFetchedAt: b.priceFetchedAt ?? a.priceFetchedAt,
        inputTokens: tokens.input,
        outputTokens: tokens.output,
        reasoningTokens: tokens.reasoning,
        cacheReadTokens: tokens.cacheRead,
        cacheWriteTokens: tokens.cacheWrite,
        cacheWrite5mTokens: tokens.cacheWrite5m,
        cacheWrite1hTokens: tokens.cacheWrite1h,
      );
    }

    final rankA = _snapshotRank(a);
    final rankB = _snapshotRank(b);
    final preferB = rankB >= rankA;
    final chosen = preferB ? b : a;
    final other = preferB ? a : b;

    if (chosen.costKind == CostKind.unknown) {
      return MessageUsage(
        costUsd: null,
        listCostUsd: chosen.listCostUsd ?? other.listCostUsd,
        allowanceUsd: chosen.allowanceUsd ?? other.allowanceUsd,
        billingSource: chosen.billingSource ?? other.billingSource,
        estimated: a.estimated || b.estimated,
        costKind: CostKind.unknown,
        costSource: chosen.costSource ?? other.costSource,
        costUnavailableReason:
            chosen.costUnavailableReason ?? other.costUnavailableReason,
        priceModelId: chosen.priceModelId ?? other.priceModelId,
        priceFetchedAt: chosen.priceFetchedAt ?? other.priceFetchedAt,
        inputTokens: tokens.input,
        outputTokens: tokens.output,
        reasoningTokens: tokens.reasoning,
        cacheReadTokens: tokens.cacheRead,
        cacheWriteTokens: tokens.cacheWrite,
        cacheWrite5mTokens: tokens.cacheWrite5m,
        cacheWrite1hTokens: tokens.cacheWrite1h,
      );
    }

    return MessageUsage(
      costUsd: chosen.costUsd ?? other.costUsd,
      listCostUsd: chosen.listCostUsd ?? other.listCostUsd,
      allowanceUsd: chosen.allowanceUsd ?? other.allowanceUsd,
      billingSource: chosen.billingSource ?? other.billingSource,
      estimated: a.estimated || b.estimated,
      costKind: chosen.costKind ?? other.costKind,
      costSource: chosen.costSource ?? other.costSource,
      costUnavailableReason: chosen.costUnavailableReason,
      priceModelId: chosen.priceModelId ?? other.priceModelId,
      priceFetchedAt: chosen.priceFetchedAt ?? other.priceFetchedAt,
      inputTokens: tokens.input,
      outputTokens: tokens.output,
      reasoningTokens: tokens.reasoning,
      cacheReadTokens: tokens.cacheRead,
      cacheWriteTokens: tokens.cacheWrite,
      cacheWrite5mTokens: tokens.cacheWrite5m,
      cacheWrite1hTokens: tokens.cacheWrite1h,
    );
  }

  /// Adds two usage snapshots across distinct API rounds/tool rounds. Any
  /// round that lacks a trustworthy total downgrades the whole total to
  /// unknown; known partial amounts are never displayed as a full total.
  static MessageUsage? accumulate(MessageUsage? a, MessageUsage? b) {
    if (a == null) return b;
    if (b == null) return a;
    final tokens = _TokenTotals(
      input: a.inputTokens + b.inputTokens,
      output: a.outputTokens + b.outputTokens,
      reasoning: a.reasoningTokens + b.reasoningTokens,
      cacheRead: a.cacheReadTokens + b.cacheReadTokens,
      cacheWrite: a.cacheWriteTokens + b.cacheWriteTokens,
      cacheWrite5m: a.cacheWrite5mTokens + b.cacheWrite5mTokens,
      cacheWrite1h: a.cacheWrite1hTokens + b.cacheWrite1hTokens,
    );
    final aHas = !a.isEmpty;
    final bHas = !b.isEmpty;
    if (!aHas && !bHas) {
      return _withTokens(tokens);
    }
    if (!aHas) return b;
    if (!bHas) return a;

    // Legacy-only rounds keep the historical summation behavior.
    if (a.costKind == null && b.costKind == null) {
      return MessageUsage(
        costUsd: _sum(a.costUsd, b.costUsd),
        listCostUsd: _sum(a.listCostUsd, b.listCostUsd),
        allowanceUsd: _sum(a.allowanceUsd, b.allowanceUsd),
        billingSource: b.billingSource ?? a.billingSource,
        estimated: a.estimated || b.estimated,
        priceModelId: b.priceModelId ?? a.priceModelId,
        priceFetchedAt: b.priceFetchedAt ?? a.priceFetchedAt,
        inputTokens: tokens.input,
        outputTokens: tokens.output,
        reasoningTokens: tokens.reasoning,
        cacheReadTokens: tokens.cacheRead,
        cacheWriteTokens: tokens.cacheWrite,
        cacheWrite5mTokens: tokens.cacheWrite5m,
        cacheWrite1hTokens: tokens.cacheWrite1h,
      );
    }

    final sideA = _classifyAccumSide(a);
    final sideB = _classifyAccumSide(b);
    if (sideA.isUnpriced || sideB.isUnpriced) {
      final anyByok = sideA.isByok || sideB.isByok;
      final reason = anyByok
          ? CostUnavailableReason.byokUpstreamSeparate
          : CostUnavailableReason.mixedRounds;
      return MessageUsage(
        costUsd: null,
        listCostUsd: _sum(a.listCostUsd, b.listCostUsd),
        allowanceUsd: _sum(a.allowanceUsd, b.allowanceUsd),
        billingSource: b.billingSource ?? a.billingSource,
        estimated: false,
        costKind: CostKind.unknown,
        costSource: CostSource.mixed,
        costUnavailableReason: reason,
        inputTokens: tokens.input,
        outputTokens: tokens.output,
        reasoningTokens: tokens.reasoning,
        cacheReadTokens: tokens.cacheRead,
        cacheWriteTokens: tokens.cacheWrite,
        cacheWrite5mTokens: tokens.cacheWrite5m,
        cacheWrite1hTokens: tokens.cacheWrite1h,
      );
    }

    final anyEstimate = sideA.estimated || sideB.estimated;
    final kind = anyEstimate
        ? _pickEstimateKind(sideA.kind, sideB.kind)
        : CostKind.actual;
    final source = sideA.source != null && sideA.source == sideB.source
        ? sideA.source
        : CostSource.mixed;
    return MessageUsage(
      costUsd: sideA.amount + sideB.amount,
      listCostUsd: _sum(a.listCostUsd, b.listCostUsd),
      allowanceUsd: _sum(a.allowanceUsd, b.allowanceUsd),
      billingSource: b.billingSource ?? a.billingSource,
      estimated: anyEstimate,
      costKind: kind,
      costSource: source,
      priceModelId: a.priceModelId == b.priceModelId ? a.priceModelId : null,
      priceFetchedAt: anyEstimate
          ? (b.priceFetchedAt ?? a.priceFetchedAt)
          : null,
      inputTokens: tokens.input,
      outputTokens: tokens.output,
      reasoningTokens: tokens.reasoning,
      cacheReadTokens: tokens.cacheRead,
      cacheWriteTokens: tokens.cacheWrite,
      cacheWrite5mTokens: tokens.cacheWrite5m,
      cacheWrite1hTokens: tokens.cacheWrite1h,
    );
  }
}

class _TokenTotals {
  const _TokenTotals({
    required this.input,
    required this.output,
    required this.reasoning,
    required this.cacheRead,
    required this.cacheWrite,
    required this.cacheWrite5m,
    required this.cacheWrite1h,
  });

  final int input;
  final int output;
  final int reasoning;
  final int cacheRead;
  final int cacheWrite;
  final int cacheWrite5m;
  final int cacheWrite1h;
}

MessageUsage _withTokens(_TokenTotals tokens) => MessageUsage(
  inputTokens: tokens.input,
  outputTokens: tokens.output,
  reasoningTokens: tokens.reasoning,
  cacheReadTokens: tokens.cacheRead,
  cacheWriteTokens: tokens.cacheWrite,
  cacheWrite5mTokens: tokens.cacheWrite5m,
  cacheWrite1hTokens: tokens.cacheWrite1h,
);

class _AccumSide {
  const _AccumSide({
    required this.kind,
    required this.source,
    required this.amount,
    required this.estimated,
    this.isUnpriced = false,
    this.isByok = false,
  });

  final String kind;
  final String? source;
  final double amount;
  final bool estimated;
  final bool isUnpriced;
  final bool isByok;
}

_AccumSide _classifyAccumSide(MessageUsage u) {
  final kind = u.costKind;
  if (kind == null) {
    final billing = (u.billingSource ?? '').toLowerCase();
    if (billing == 'free') {
      return const _AccumSide(
        kind: CostKind.actual,
        source: CostSource.opencodeUsage,
        amount: 0,
        estimated: false,
      );
    }
    if (u.hasCost && billing != 'go' && billing != 'go-plus') {
      final amount = u.costUsd ?? u.listCostUsd ?? u.allowanceUsd;
      if (amount != null && amount.isFinite && amount >= 0) {
        return _AccumSide(
          kind: u.estimated ? CostKind.providerEstimate : CostKind.actual,
          source: CostSource.opencodeUsage,
          amount: amount,
          estimated: u.estimated,
        );
      }
    }
    return const _AccumSide(
      kind: CostKind.unknown,
      source: null,
      amount: 0,
      estimated: false,
      isUnpriced: true,
    );
  }
  switch (kind) {
    case CostKind.unknown:
      return const _AccumSide(
        kind: CostKind.unknown,
        source: null,
        amount: 0,
        estimated: false,
        isUnpriced: true,
      );
    case CostKind.byokFee:
      return const _AccumSide(
        kind: CostKind.byokFee,
        source: CostSource.openrouterUsage,
        amount: 0,
        estimated: false,
        isUnpriced: true,
        isByok: true,
      );
    case CostKind.actual:
      final amount = u.costUsd;
      if (amount == null || !amount.isFinite || amount < 0) {
        return const _AccumSide(
          kind: CostKind.unknown,
          source: null,
          amount: 0,
          estimated: false,
          isUnpriced: true,
        );
      }
      return _AccumSide(
        kind: CostKind.actual,
        source: u.costSource ?? CostSource.opencodeUsage,
        amount: amount,
        estimated: false,
      );
    case CostKind.customEstimate:
    case CostKind.providerEstimate:
    case CostKind.referenceEstimate:
      final amount = u.costUsd;
      if (amount == null || !amount.isFinite || amount < 0) {
        return const _AccumSide(
          kind: CostKind.unknown,
          source: null,
          amount: 0,
          estimated: false,
          isUnpriced: true,
        );
      }
      return _AccumSide(
        kind: kind,
        source: u.costSource ?? CostSource.mixed,
        amount: amount,
        estimated: true,
      );
    default:
      return const _AccumSide(
        kind: CostKind.unknown,
        source: null,
        amount: 0,
        estimated: false,
        isUnpriced: true,
      );
  }
}

String _pickEstimateKind(String a, String b) {
  int rank(String kind) {
    if (kind == CostKind.customEstimate) return 3;
    if (kind == CostKind.providerEstimate) return 2;
    if (kind == CostKind.referenceEstimate) return 1;
    return 0;
  }

  return rank(a) >= rank(b) ? a : b;
}

int _snapshotRank(MessageUsage u) {
  final kind = u.costKind;
  if (kind == CostKind.actual) return 4;
  if (kind == CostKind.byokFee) return 2;
  if (CostKind.isEstimate(kind)) return 2;
  if (kind == CostKind.unknown) return 1;
  if (u.hasCost) return 3;
  return 0;
}

double? _sum(double? a, double? b) {
  if (a == null) return b;
  if (b == null) return a;
  return a + b;
}

double? _asDouble(dynamic value) {
  double? parsed;
  if (value is num) {
    parsed = value.toDouble();
  } else if (value is String) {
    parsed = double.tryParse(value.trim());
  }
  if (parsed == null || !parsed.isFinite || parsed < 0) return null;
  return parsed;
}

int _asInt(dynamic value) {
  int parsed = 0;
  if (value is num) {
    parsed = value.toInt();
  } else if (value is String) {
    parsed = int.tryParse(value.trim()) ?? 0;
  }
  return parsed < 0 ? 0 : parsed;
}

String? _asString(dynamic value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? null : text;
}
