library;

/// Cost trust classes. Stored as strings in MessageUsage JSON to stay
/// backward-compatible with legacy OpenCode usage payloads.
abstract final class CostKind {
  static const String actual = 'actual';
  static const String providerEstimate = 'providerEstimate';
  static const String customEstimate = 'customEstimate';
  static const String referenceEstimate = 'referenceEstimate';
  static const String byokFee = 'byokFee';
  static const String unknown = 'unknown';

  static const Set<String> values = <String>{
    actual,
    providerEstimate,
    customEstimate,
    referenceEstimate,
    byokFee,
    unknown,
  };

  static String? tryParse(Object? raw) {
    final value = raw?.toString().trim();
    if (value == null || value.isEmpty) return null;
    return values.contains(value) ? value : null;
  }

  static bool isEstimate(String? kind) =>
      kind == customEstimate ||
      kind == providerEstimate ||
      kind == referenceEstimate;

  static bool isPricedTotal(String? kind) => kind == actual || isEstimate(kind);
}

abstract final class CostSource {
  static const String openrouterUsage = 'openrouterUsage';
  static const String openrouterModels = 'openrouterModels';
  static const String tokenrouterPricing = 'tokenrouterPricing';
  static const String modelsDev = 'modelsDev';
  static const String customOverride = 'customOverride';
  static const String opencodeUsage = 'opencodeUsage';
  static const String mixed = 'mixed';

  static const Set<String> values = <String>{
    openrouterUsage,
    openrouterModels,
    tokenrouterPricing,
    modelsDev,
    customOverride,
    opencodeUsage,
    mixed,
  };

  static String? tryParse(Object? raw) {
    final value = raw?.toString().trim();
    if (value == null || value.isEmpty) return null;
    return values.contains(value) ? value : null;
  }
}

abstract final class CostUnavailableReason {
  static const String missingPrice = 'missingPrice';
  static const String incompleteUsage = 'incompleteUsage';
  static const String unsupportedPricing = 'unsupportedPricing';
  static const String byokUpstreamSeparate = 'byokUpstreamSeparate';
  static const String untrustedHost = 'untrustedHost';
  static const String oauthSubscription = 'oauthSubscription';
  static const String vertexAI = 'vertexAI';
  static const String mixedRounds = 'mixedRounds';
  static const String legacyMissingUsage = 'legacyMissingUsage';

  static const Set<String> values = <String>{
    missingPrice,
    incompleteUsage,
    unsupportedPricing,
    byokUpstreamSeparate,
    untrustedHost,
    oauthSubscription,
    vertexAI,
    mixedRounds,
    legacyMissingUsage,
  };

  static String? tryParse(Object? raw) {
    final value = raw?.toString().trim();
    if (value == null || value.isEmpty) return null;
    return values.contains(value) ? value : null;
  }
}

/// Token buckets normalized across provider wires. All values are in tokens
/// and represent one API request/round (never summed across streaming chunks).
class UsageBuckets {
  const UsageBuckets({
    this.uncachedInput = 0,
    this.cacheRead = 0,
    this.cacheWrite = 0,
    this.cacheWrite5m = 0,
    this.cacheWrite1h = 0,
    this.output = 0,
    this.reasoning = 0,
    this.inputReported = false,
    this.outputReported = false,
    this.cacheReadReported = false,
    this.cacheWriteReported = false,
    this.cacheWrite5mReported = false,
    this.cacheWrite1hReported = false,
    this.reasoningReported = false,
    this.inconsistent = false,
  });

  final int uncachedInput;
  final int cacheRead;
  final int cacheWrite;
  final int cacheWrite5m;
  final int cacheWrite1h;
  final int output;
  final int reasoning;

  final bool inputReported;
  final bool outputReported;
  final bool cacheReadReported;
  final bool cacheWriteReported;
  final bool cacheWrite5mReported;
  final bool cacheWrite1hReported;
  final bool reasoningReported;

  /// True when the wire's uncached arithmetic went negative (e.g. cached +
  /// cache-write exceeded total prompt tokens); fail closed instead of guessing.
  final bool inconsistent;

  int get totalInputTokens =>
      uncachedInput + cacheRead + cacheWrite + cacheWrite5m + cacheWrite1h;

  bool get hasAnyTokens =>
      totalInputTokens > 0 ||
      output > 0 ||
      reasoning > 0 ||
      cacheWrite > 0 ||
      cacheWrite5m > 0 ||
      cacheWrite1h > 0;

  static UsageBuckets mergeSnapshots(UsageBuckets a, UsageBuckets b) {
    int maxInt(int x, int y) => x > y ? x : y;
    return UsageBuckets(
      uncachedInput: maxInt(a.uncachedInput, b.uncachedInput),
      cacheRead: maxInt(a.cacheRead, b.cacheRead),
      cacheWrite: maxInt(a.cacheWrite, b.cacheWrite),
      cacheWrite5m: maxInt(a.cacheWrite5m, b.cacheWrite5m),
      cacheWrite1h: maxInt(a.cacheWrite1h, b.cacheWrite1h),
      output: maxInt(a.output, b.output),
      reasoning: maxInt(a.reasoning, b.reasoning),
      inputReported: a.inputReported || b.inputReported,
      outputReported: a.outputReported || b.outputReported,
      cacheReadReported: a.cacheReadReported || b.cacheReadReported,
      cacheWriteReported: a.cacheWriteReported || b.cacheWriteReported,
      cacheWrite5mReported: a.cacheWrite5mReported || b.cacheWrite5mReported,
      cacheWrite1hReported: a.cacheWrite1hReported || b.cacheWrite1hReported,
      reasoningReported: a.reasoningReported || b.reasoningReported,
      inconsistent: a.inconsistent || b.inconsistent,
    );
  }
}

/// USD per 1M tokens. Null means the source does not publish that rate.
class PriceRates {
  const PriceRates({
    this.input,
    this.output,
    this.cacheRead,
    this.cacheWrite,
    this.cacheWrite5m,
    this.cacheWrite1h,
    this.reasoning,
  });

  final double? input;
  final double? output;
  final double? cacheRead;
  final double? cacheWrite;
  final double? cacheWrite5m;
  final double? cacheWrite1h;
  final double? reasoning;

  bool get isEmpty =>
      input == null &&
      output == null &&
      cacheRead == null &&
      cacheWrite == null &&
      cacheWrite5m == null &&
      cacheWrite1h == null &&
      reasoning == null;

  bool get hasAny => !isEmpty;

  static PriceRates? fromModelsDevMap(Map? raw) {
    if (raw == null) return null;
    double? read(String key) => _finiteNonNegative(raw[key]);
    final rates = PriceRates(
      input: read('input'),
      output: read('output'),
      cacheRead: read('cache_read'),
      cacheWrite: read('cache_write'),
      reasoning: read('reasoning'),
    );
    return rates.isEmpty ? null : rates;
  }
}

class PriceTier {
  const PriceTier({required this.size, required this.rates});

  final int size;
  final PriceRates rates;
}

class ModelPricing {
  const ModelPricing({
    required this.base,
    this.tiers = const <PriceTier>[],
    this.ambiguous = false,
  });

  final PriceRates base;
  final List<PriceTier> tiers;
  final bool ambiguous;

  bool get hasTiers => tiers.isNotEmpty;

  static ModelPricing? fromModelsDevCost(Map? raw) {
    if (raw == null) return null;
    final base = PriceRates.fromModelsDevMap(raw);
    if (base == null) return null;

    final tiers = <PriceTier>[];
    var ambiguous = false;
    final rawTiers = raw['tiers'];
    if (rawTiers is List) {
      for (final item in rawTiers) {
        if (item is! Map) {
          ambiguous = true;
          continue;
        }
        final tierRaw = item['tier'];
        if (tierRaw is! Map) {
          ambiguous = true;
          continue;
        }
        final type = tierRaw['type']?.toString();
        final sizeRaw = tierRaw['size'];
        if (type != 'context' || sizeRaw is! num || sizeRaw <= 0) {
          ambiguous = true;
          continue;
        }
        final rates = PriceRates.fromModelsDevMap(item);
        if (rates == null) {
          ambiguous = true;
          continue;
        }
        tiers.add(PriceTier(size: sizeRaw.toInt(), rates: rates));
      }
    }

    final over200 = raw['context_over_200k'];
    if (over200 is Map) {
      final rates = PriceRates.fromModelsDevMap(over200);
      if (rates != null) {
        PriceTier? existing;
        for (final tier in tiers) {
          if (tier.size == 200000) {
            existing = tier;
            break;
          }
        }
        if (existing != null) {
          if (!_ratesEqual(existing.rates, rates)) ambiguous = true;
        } else if (tiers.isNotEmpty) {
          ambiguous = true;
        } else {
          tiers.add(PriceTier(size: 200000, rates: rates));
        }
      } else {
        ambiguous = true;
      }
    }

    tiers.sort((a, b) => a.size.compareTo(b.size));
    return ModelPricing(base: base, tiers: tiers, ambiguous: ambiguous);
  }

  static bool _ratesEqual(PriceRates a, PriceRates b) {
    bool eq(double? x, double? y) {
      if (x == null && y == null) return true;
      if (x == null || y == null) return false;
      return (x - y).abs() <= 1e-12;
    }

    return eq(a.input, b.input) &&
        eq(a.output, b.output) &&
        eq(a.cacheRead, b.cacheRead) &&
        eq(a.cacheWrite, b.cacheWrite) &&
        eq(a.reasoning, b.reasoning);
  }
}

/// A resolved automatic price source quote (never includes user overrides).
class PriceQuote {
  const PriceQuote({
    required this.source,
    required this.modelId,
    required this.base,
    this.tiers = const <PriceTier>[],
    this.fetchedAt,
    this.ambiguous = false,
    this.unavailableReason,
  });

  final String source;
  final String modelId;
  final PriceRates base;
  final List<PriceTier> tiers;
  final String? fetchedAt;
  final bool ambiguous;
  final String? unavailableReason;

  bool get usable => unavailableReason == null && !ambiguous && !base.isEmpty;

  bool get hasTiers => tiers.isNotEmpty;
}

double? _finiteNonNegative(Object? value) {
  double? parsed;
  if (value is num) {
    parsed = value.toDouble();
  } else if (value is String) {
    parsed = double.tryParse(value.trim());
  }
  if (parsed == null || !parsed.isFinite || parsed < 0) return null;
  return parsed;
}

double? parseFiniteNonNegativePrice(Object? value) => _finiteNonNegative(value);
