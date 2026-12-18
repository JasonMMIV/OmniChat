import '../../models/message_usage.dart';
import '../../providers/settings_provider.dart';
import '../model_catalog/model_catalog.dart';
import 'model_price_override.dart';
import 'pricing_service.dart';
import 'pricing_types.dart';
import 'provider_identity.dart';

/// Result of an automatic price lookup (no user overrides).
class AutoPriceLookup {
  const AutoPriceLookup({
    required this.identity,
    this.quote,
    this.unavailableReason,
  });

  final PricingProviderIdentity identity;
  final PriceQuote? quote;
  final String? unavailableReason;

  bool get hasAutoPrice =>
      quote != null &&
      quote!.unavailableReason == null &&
      !quote!.ambiguous &&
      !quote!.base.isEmpty;

  String? get effectiveUnavailableReason {
    if (hasAutoPrice) return null;
    return unavailableReason ??
        quote?.unavailableReason ??
        CostUnavailableReason.missingPrice;
  }
}

class CostEstimate {
  const CostEstimate._({
    required this.costKind,
    this.costSource,
    this.costUnavailableReason,
    this.costUsd,
    this.priceModelId,
    this.priceFetchedAt,
  });

  factory CostEstimate.unknown(String reason, {String? costSource}) =>
      CostEstimate._(
        costKind: CostKind.unknown,
        costSource: costSource,
        costUnavailableReason: reason,
      );

  factory CostEstimate.priced({
    required String costKind,
    required String costSource,
    required double costUsd,
    required String priceModelId,
    String? priceFetchedAt,
  }) => CostEstimate._(
    costKind: costKind,
    costSource: costSource,
    costUsd: costUsd,
    priceModelId: priceModelId,
    priceFetchedAt: priceFetchedAt,
  );

  final String costKind;
  final String? costSource;
  final String? costUnavailableReason;
  final double? costUsd;
  final String? priceModelId;
  final String? priceFetchedAt;

  bool get ok =>
      costKind != CostKind.unknown &&
      costUsd != null &&
      costUsd!.isFinite &&
      costUsd! >= 0;

  bool get estimated => CostKind.isEstimate(costKind);
}

/// Resolves provider identity + published price source + user overrides and
/// produces a fail-closed [MessageUsage] for one API round.
abstract final class CostResolver {
  static AutoPriceLookup lookupAutoPrice({
    required ProviderConfig config,
    required String logicalModelId,
    required String upstreamModelId,
  }) {
    final identity = PricingProviderIdentity.resolve(config);
    if (identity.excludedReason != null) {
      return AutoPriceLookup(
        identity: identity,
        unavailableReason: identity.excludedReason,
      );
    }
    switch (identity.kind) {
      case PricingProviderKind.tokenRouter:
        final quote = PricingService.instance.tokenRouterQuote(upstreamModelId);
        if (quote == null) {
          return AutoPriceLookup(
            identity: identity,
            unavailableReason: CostUnavailableReason.missingPrice,
          );
        }
        return AutoPriceLookup(
          identity: identity,
          quote: quote,
          unavailableReason:
              quote.unavailableReason ??
              (quote.ambiguous
                  ? CostUnavailableReason.unsupportedPricing
                  : null),
        );
      case PricingProviderKind.openRouter:
        final quote = PricingService.instance.openRouterQuote(upstreamModelId);
        if (quote == null) {
          return AutoPriceLookup(
            identity: identity,
            unavailableReason: CostUnavailableReason.missingPrice,
          );
        }
        return AutoPriceLookup(
          identity: identity,
          quote: quote,
          unavailableReason:
              quote.unavailableReason ??
              (quote.ambiguous
                  ? CostUnavailableReason.unsupportedPricing
                  : null),
        );
      case PricingProviderKind.openAi:
      case PricingProviderKind.anthropic:
      case PricingProviderKind.googleGemini:
      case PricingProviderKind.mistral:
      case PricingProviderKind.xAi:
        final providerId = identity.modelsDevProviderId;
        final catalog = ModelCatalog.instance;
        final model = (providerId == null || catalog == null)
            ? null
            : catalog.pricingForExact(
                providerId: providerId,
                modelId: upstreamModelId,
              );
        final pricing = model?.pricing;
        if (pricing == null) {
          return AutoPriceLookup(
            identity: identity,
            unavailableReason: CostUnavailableReason.missingPrice,
          );
        }
        if (pricing.ambiguous) {
          return AutoPriceLookup(
            identity: identity,
            unavailableReason: CostUnavailableReason.unsupportedPricing,
          );
        }
        return AutoPriceLookup(
          identity: identity,
          quote: PriceQuote(
            source: CostSource.modelsDev,
            modelId: upstreamModelId,
            base: pricing.base,
            tiers: pricing.tiers,
          ),
        );
      case PricingProviderKind.openCode:
        return AutoPriceLookup(
          identity: identity,
          unavailableReason: CostUnavailableReason.untrustedHost,
        );
      case PricingProviderKind.oauthExcluded:
      case PricingProviderKind.vertexExcluded:
      case PricingProviderKind.other:
        return AutoPriceLookup(
          identity: identity,
          unavailableReason:
              identity.excludedReason ?? CostUnavailableReason.untrustedHost,
        );
    }
  }

  static MessageUsage resolveMessageUsage({
    required MessageUsage usage,
    required UsageBuckets buckets,
    required ProviderConfig config,
    required String logicalModelId,
    required String upstreamModelId,
    required Map<String, dynamic> rawUsage,
    bool allowTokenPricing = true,
  }) {
    try {
      if (usage.costKind == CostKind.actual ||
          usage.costKind == CostKind.byokFee) {
        return usage;
      }
      final identity = PricingProviderIdentity.resolve(config);

      // Only the exact OpenRouter host has a verified USD usage.cost contract.
      if (identity.kind == PricingProviderKind.openRouter) {
        final isByok = rawUsage['is_byok'] == true;
        final costRaw = rawUsage['cost'];
        final cost = parseFiniteNonNegativePrice(costRaw);
        if (isByok) {
          if (cost != null) {
            return _withCost(
              usage,
              costUsd: cost,
              estimated: false,
              costKind: CostKind.byokFee,
              costSource: CostSource.openrouterUsage,
              costUnavailableReason: CostUnavailableReason.byokUpstreamSeparate,
              priceModelId: upstreamModelId,
            );
          }
          return _withUnknown(
            usage,
            CostUnavailableReason.byokUpstreamSeparate,
          );
        }
        if (costRaw != null) {
          if (cost != null) {
            return _withCost(
              usage,
              costUsd: cost,
              estimated: false,
              costKind: CostKind.actual,
              costSource: CostSource.openrouterUsage,
              priceModelId: upstreamModelId,
            );
          }
          return _withUnknown(usage, CostUnavailableReason.unsupportedPricing);
        }
      }

      if (!allowTokenPricing) {
        return _withUnknown(usage, CostUnavailableReason.unsupportedPricing);
      }

      final autoLookup = lookupAutoPrice(
        config: config,
        logicalModelId: logicalModelId,
        upstreamModelId: upstreamModelId,
      );
      final override = ModelPricingOverride.fromOverrideMap(
        config.modelOverrides[logicalModelId],
      );
      final estimate = CostEstimator.estimateRound(
        buckets: buckets,
        override: override,
        autoLookup: autoLookup,
        priceModelId: upstreamModelId,
      );
      if (!estimate.ok) {
        return _withUnknown(
          usage,
          estimate.costUnavailableReason ?? CostUnavailableReason.missingPrice,
        );
      }
      return _withCost(
        usage,
        costUsd: estimate.costUsd,
        estimated: estimate.estimated,
        costKind: estimate.costKind,
        costSource: estimate.costSource,
        priceModelId: estimate.priceModelId,
        priceFetchedAt: estimate.priceFetchedAt,
      );
    } catch (_) {
      return _withUnknown(usage, CostUnavailableReason.incompleteUsage);
    }
  }

  static MessageUsage _withCost(
    MessageUsage usage, {
    required double? costUsd,
    required bool estimated,
    required String costKind,
    String? costSource,
    String? costUnavailableReason,
    String? priceModelId,
    String? priceFetchedAt,
  }) {
    return MessageUsage(
      costUsd: costUsd,
      listCostUsd: usage.listCostUsd,
      allowanceUsd: usage.allowanceUsd,
      billingSource: usage.billingSource,
      estimated: estimated,
      costKind: costKind,
      costSource: costSource,
      costUnavailableReason: costUnavailableReason,
      priceModelId: priceModelId,
      priceFetchedAt: priceFetchedAt,
      inputTokens: usage.inputTokens,
      outputTokens: usage.outputTokens,
      reasoningTokens: usage.reasoningTokens,
      cacheReadTokens: usage.cacheReadTokens,
      cacheWriteTokens: usage.cacheWriteTokens,
      cacheWrite5mTokens: usage.cacheWrite5mTokens,
      cacheWrite1hTokens: usage.cacheWrite1hTokens,
    );
  }

  static MessageUsage _withUnknown(MessageUsage usage, String reason) {
    return MessageUsage(
      estimated: false,
      costKind: CostKind.unknown,
      costUnavailableReason: reason,
      inputTokens: usage.inputTokens,
      outputTokens: usage.outputTokens,
      reasoningTokens: usage.reasoningTokens,
      cacheReadTokens: usage.cacheReadTokens,
      cacheWriteTokens: usage.cacheWriteTokens,
      cacheWrite5mTokens: usage.cacheWrite5mTokens,
      cacheWrite1hTokens: usage.cacheWrite1hTokens,
    );
  }
}

/// Pure fail-closed calculator for one API round. Pricing is computed before
/// rounds are accumulated so context tiers use the single-round input size.
abstract final class CostEstimator {
  static CostEstimate estimateRound({
    required UsageBuckets buckets,
    required ModelPricingOverride? override,
    required AutoPriceLookup autoLookup,
    String? priceModelId,
  }) {
    final autoReason =
        autoLookup.effectiveUnavailableReason ??
        CostUnavailableReason.missingPrice;
    final autoQuote = autoLookup.hasAutoPrice ? autoLookup.quote : null;

    PriceRates? autoRates;
    if (autoQuote != null) {
      final totalInput = buckets.totalInputTokens;
      if (autoQuote.tiers.isNotEmpty) {
        final sorted = List<PriceTier>.of(autoQuote.tiers)
          ..sort((a, b) => a.size.compareTo(b.size));
        PriceTier? selected;
        for (final tier in sorted) {
          if (totalInput > tier.size) {
            selected = tier;
          }
        }
        autoRates = selected?.rates ?? autoQuote.base;
      } else {
        autoRates = autoQuote.base;
      }
    }

    if (buckets.inconsistent) {
      return CostEstimate.unknown(CostUnavailableReason.incompleteUsage);
    }

    var positiveCacheReadRate = false;
    for (final rate in <double?>[override?.cacheRead, autoRates?.cacheRead]) {
      if (rate != null && rate.isFinite && rate > 0) {
        positiveCacheReadRate = true;
      }
    }
    if (positiveCacheReadRate &&
        buckets.cacheRead == 0 &&
        !buckets.cacheReadReported) {
      return CostEstimate.unknown(CostUnavailableReason.incompleteUsage);
    }

    // Per-wire x per-model completeness: if the model/override has a positive
    // cache-write rate and the wire cannot report cache-write tokens, fail
    // closed rather than assuming zero.
    var positiveCacheWriteRate = false;
    for (final rate in <double?>[
      override?.cacheWrite,
      autoRates?.cacheWrite,
      autoRates?.cacheWrite5m,
      autoRates?.cacheWrite1h,
    ]) {
      if (rate != null && rate.isFinite && rate > 0) {
        positiveCacheWriteRate = true;
      }
    }
    final anyCacheWriteTokens =
        buckets.cacheWrite > 0 ||
        buckets.cacheWrite5m > 0 ||
        buckets.cacheWrite1h > 0;
    final anyCacheWriteReported =
        buckets.cacheWriteReported ||
        buckets.cacheWrite5mReported ||
        buckets.cacheWrite1hReported;
    if (positiveCacheWriteRate &&
        !anyCacheWriteTokens &&
        !anyCacheWriteReported) {
      return CostEstimate.unknown(CostUnavailableReason.incompleteUsage);
    }

    // A generic cacheWrite bucket cannot be split when the auto source carries
    // distinct 5m/1h rates and there is no fixed override for cache write.
    if (buckets.cacheWrite > 0 &&
        override?.cacheWrite == null &&
        autoRates?.cacheWrite5m != null &&
        autoRates?.cacheWrite1h != null &&
        (autoRates!.cacheWrite5m! - autoRates.cacheWrite1h!).abs() > 1e-12) {
      return CostEstimate.unknown(CostUnavailableReason.incompleteUsage);
    }

    var anyOverrideUsed = false;
    var anyAutoUsed = false;
    String? failReason;
    var total = 0.0;

    double? addBucket(
      int tokens,
      double? overrideRate,
      double? autoRate, {
      String? customFailReason,
    }) {
      if (tokens <= 0) return 0.0;
      double? rate;
      if (overrideRate != null) {
        rate = overrideRate;
        anyOverrideUsed = true;
      } else if (autoRate != null) {
        rate = autoRate;
        anyAutoUsed = true;
      } else {
        failReason ??=
            customFailReason ??
            (autoQuote == null
                ? autoReason
                : CostUnavailableReason.missingPrice);
        return null;
      }
      if (!rate.isFinite || rate < 0) {
        failReason ??= CostUnavailableReason.missingPrice;
        return null;
      }
      return tokens * rate;
    }

    final inputCost = addBucket(
      buckets.uncachedInput,
      override?.input,
      autoRates?.input,
    );
    if (failReason == null && inputCost != null) total += inputCost;

    final cacheReadCost = addBucket(
      buckets.cacheRead,
      override?.cacheRead,
      autoRates?.cacheRead,
    );
    if (failReason == null && cacheReadCost != null) total += cacheReadCost;

    final cacheWriteCost = addBucket(
      buckets.cacheWrite,
      override?.cacheWrite,
      autoRates?.cacheWrite,
    );
    if (failReason == null && cacheWriteCost != null) total += cacheWriteCost;

    final cacheWrite5mCost = addBucket(
      buckets.cacheWrite5m,
      override?.cacheWrite,
      autoRates?.cacheWrite5m ?? autoRates?.cacheWrite,
    );
    if (failReason == null && cacheWrite5mCost != null) {
      total += cacheWrite5mCost;
    }

    final cacheWrite1hCost = addBucket(
      buckets.cacheWrite1h,
      override?.cacheWrite,
      autoRates?.cacheWrite1h ?? autoRates?.cacheWrite,
    );
    if (failReason == null && cacheWrite1hCost != null) {
      total += cacheWrite1hCost;
    }

    if (failReason == null && buckets.output > 0) {
      if (override?.output != null) {
        final outRate = override!.output!;
        if (!outRate.isFinite || outRate < 0) {
          failReason ??= CostUnavailableReason.missingPrice;
        } else {
          anyOverrideUsed = true;
          total += buckets.output * outRate;
        }
      } else if (autoRates?.output == null) {
        failReason ??= autoQuote == null
            ? autoReason
            : CostUnavailableReason.missingPrice;
      } else {
        final outRate = autoRates!.output!;
        final reasoningRate = autoRates.reasoning;
        if (!outRate.isFinite || outRate < 0) {
          failReason ??= CostUnavailableReason.missingPrice;
        } else if (reasoningRate != null &&
            reasoningRate.isFinite &&
            (reasoningRate - outRate).abs() > 1e-12) {
          if (!buckets.reasoningReported ||
              buckets.reasoning > buckets.output) {
            failReason ??= CostUnavailableReason.incompleteUsage;
          } else {
            final normalOutput = buckets.output - buckets.reasoning;
            anyAutoUsed = true;
            total += normalOutput * outRate + buckets.reasoning * reasoningRate;
          }
        } else {
          anyAutoUsed = true;
          total += buckets.output * outRate;
        }
      }
    }

    if (failReason != null) {
      return CostEstimate.unknown(failReason!);
    }

    final hasAnyUsage = buckets.hasAnyTokens;
    if (!hasAnyUsage) {
      if (override?.hasAny == true) {
        anyOverrideUsed = true;
      } else if (autoQuote != null) {
        anyAutoUsed = true;
      } else {
        return CostEstimate.unknown(autoReason);
      }
    }

    if (!total.isFinite || total < 0) {
      return CostEstimate.unknown(CostUnavailableReason.incompleteUsage);
    }
    final costUsd = total / 1000000;
    if (!costUsd.isFinite || costUsd < 0) {
      return CostEstimate.unknown(CostUnavailableReason.incompleteUsage);
    }
    final modelId = priceModelId ?? autoQuote?.modelId ?? '';

    if (anyOverrideUsed) {
      return CostEstimate.priced(
        costKind: CostKind.customEstimate,
        costSource: CostSource.customOverride,
        costUsd: costUsd,
        priceModelId: modelId,
        priceFetchedAt: anyAutoUsed ? autoQuote?.fetchedAt : null,
      );
    }
    if (autoQuote != null && anyAutoUsed) {
      final kind = autoQuote.source == CostSource.modelsDev
          ? CostKind.referenceEstimate
          : CostKind.providerEstimate;
      return CostEstimate.priced(
        costKind: kind,
        costSource: autoQuote.source,
        costUsd: costUsd,
        priceModelId: modelId,
        priceFetchedAt: autoQuote.fetchedAt,
      );
    }
    return CostEstimate.unknown(autoReason);
  }
}
