import '../../providers/settings_provider.dart';
import 'pricing_types.dart';

/// Provider classes relevant to pricing/resolution.
enum PricingProviderKind {
  openCode,
  openRouter,
  tokenRouter,
  openAi,
  anthropic,
  googleGemini,
  mistral,
  xAi,
  oauthExcluded,
  vertexExcluded,
  other,
}

/// Exact-provider classification for pricing purposes.
///
/// OAuth subscriptions and Vertex AI are excluded BEFORE any host comparison:
/// their base URLs look like first-party hosts but are not billed at official
/// per-token API prices.
class PricingProviderIdentity {
  const PricingProviderIdentity._({
    required this.kind,
    this.excludedReason,
    this.modelsDevProviderId,
    this.canonicalHost,
  });

  final PricingProviderKind kind;
  final String? excludedReason;
  final String? modelsDevProviderId;
  final String? canonicalHost;

  bool get isExcluded => excludedReason != null;

  bool get isDirectOfficial => modelsDevProviderId != null;

  bool get isAggregator =>
      kind == PricingProviderKind.openRouter ||
      kind == PricingProviderKind.tokenRouter ||
      kind == PricingProviderKind.openCode;

  String get stableKey => kind.name;

  static PricingProviderIdentity resolve(ProviderConfig config) {
    // Flags win over baseUrl: Claude/Grok OAuth use first-party-looking hosts
    // and Vertex AI reuses the Gemini baseUrl while calling aiplatform.
    if (config.oauthProvider != null || config.isOAuth) {
      return const PricingProviderIdentity._(
        kind: PricingProviderKind.oauthExcluded,
        excludedReason: CostUnavailableReason.oauthSubscription,
      );
    }
    if (config.vertexAI == true) {
      return const PricingProviderIdentity._(
        kind: PricingProviderKind.vertexExcluded,
        excludedReason: CostUnavailableReason.vertexAI,
      );
    }

    final raw = config.baseUrl.trim();
    final uri = Uri.tryParse(raw);
    if (uri == null ||
        uri.scheme.toLowerCase() != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      return const PricingProviderIdentity._(kind: PricingProviderKind.other);
    }
    if (uri.hasPort && uri.port != 443) {
      return const PricingProviderIdentity._(kind: PricingProviderKind.other);
    }
    final host = uri.host.toLowerCase();
    switch (host) {
      case 'opencode.ai':
        return PricingProviderIdentity._(
          kind: PricingProviderKind.openCode,
          canonicalHost: host,
        );
      case 'openrouter.ai':
        return PricingProviderIdentity._(
          kind: PricingProviderKind.openRouter,
          canonicalHost: host,
        );
      case 'api.tokenrouter.com':
        return PricingProviderIdentity._(
          kind: PricingProviderKind.tokenRouter,
          canonicalHost: host,
        );
      case 'api.openai.com':
        return PricingProviderIdentity._(
          kind: PricingProviderKind.openAi,
          modelsDevProviderId: 'openai',
          canonicalHost: host,
        );
      case 'api.anthropic.com':
        return PricingProviderIdentity._(
          kind: PricingProviderKind.anthropic,
          modelsDevProviderId: 'anthropic',
          canonicalHost: host,
        );
      case 'generativelanguage.googleapis.com':
        return PricingProviderIdentity._(
          kind: PricingProviderKind.googleGemini,
          modelsDevProviderId: 'google',
          canonicalHost: host,
        );
      case 'api.mistral.ai':
        return PricingProviderIdentity._(
          kind: PricingProviderKind.mistral,
          modelsDevProviderId: 'mistral',
          canonicalHost: host,
        );
      case 'api.x.ai':
        return PricingProviderIdentity._(
          kind: PricingProviderKind.xAi,
          modelsDevProviderId: 'xai',
          canonicalHost: host,
        );
      default:
        return const PricingProviderIdentity._(kind: PricingProviderKind.other);
    }
  }

  /// Resolve the upstream model id actually sent to the wire (logical key +
  /// `modelOverrides[key].apiModelId`). Route suffixes are preserved.
  static String resolveUpstreamModelId(
    ProviderConfig config,
    String logicalModelId,
  ) {
    final entry = config.modelOverrides[logicalModelId];
    if (entry is Map) {
      final raw = (entry['apiModelId'] ?? entry['api_model_id'])
          ?.toString()
          .trim();
      if (raw != null && raw.isNotEmpty) return raw;
    }
    return logicalModelId;
  }
}
