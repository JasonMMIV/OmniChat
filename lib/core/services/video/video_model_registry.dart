// Single source of truth for "is this model a video-output model?".
//
// A Seedance model is a video-output model only when:
//   1. the provider is OpenAI-compatible and the model is enabled;
//   2. the provider host is on the Ark whitelist, OR the per-model override
//      explicitly selects `videoProtocol == 'ark_video'` (relays must opt in);
//   3. the upstream id / logical id / display name parses as Seedance.
//
// Catalog output modalities are deliberately NOT consulted: models.dev may not
// list Seedance and relay aliases are unreliable.

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../../providers/settings_provider.dart';
import '../api/model_override_values.dart';
import 'seedance_models.dart';
import 'video_model_capabilities.dart';

abstract final class VideoModelRegistry {
  VideoModelRegistry._();

  /// Test seam: allow local fake hosts (http/https, any host without userInfo)
  /// as if they were Ark hosts. Reset to false after the test.
  @visibleForTesting
  static bool debugAllowAnyHost = false;

  static ProviderKind _apiKind(ProviderConfig cfg) {
    final kind = ProviderConfig.classify(
      cfg.id,
      explicitType: cfg.providerType,
    );
    return kind == ProviderKind.neuralwatt ? ProviderKind.openai : kind;
  }

  /// True when [cfg]'s base URL is an official Ark endpoint on https without
  /// userInfo (`ark.*.volces.com` / `ark.*.bytepluses.com`).
  static bool isArkHost(ProviderConfig cfg) {
    final uri = Uri.tryParse(cfg.baseUrl.trim());
    if (uri == null) return false;
    if (uri.userInfo.isNotEmpty) return false;
    final scheme = uri.scheme.toLowerCase();
    if (debugAllowAnyHost) {
      return (scheme == 'http' || scheme == 'https') && uri.host.isNotEmpty;
    }
    if (scheme != 'https') return false;
    final host = uri.host.toLowerCase();
    if (host.isEmpty) return false;
    return host.startsWith('ark.') &&
        (host.endsWith('.volces.com') || host.endsWith('.bytepluses.com'));
  }

  /// Per-model override map (read-only).
  static Map<String, dynamic> overrideFor(ProviderConfig cfg, String modelId) {
    final raw = cfg.modelOverrides[modelId];
    if (raw is Map) return raw.map((k, v) => MapEntry(k.toString(), v));
    return const <String, dynamic>{};
  }

  /// Explicit `videoProtocol` override, or null when unset / `auto`.
  static String? explicitProtocol(ProviderConfig cfg, String modelId) {
    final raw = overrideFor(
      cfg,
      modelId,
    )[kVideoProtocolOverrideKey]?.toString().trim().toLowerCase();
    if (raw == null || raw.isEmpty || raw == 'auto') return null;
    return raw;
  }

  /// Display name candidate for family parsing (override `name` first).
  static String? _displayName(ProviderConfig cfg, String modelId) {
    final name = overrideFor(cfg, modelId)['name']?.toString().trim();
    return (name == null || name.isEmpty) ? null : name;
  }

  /// Resolves the Seedance family for this model, regardless of host gating.
  static String? seedanceFamily(ProviderConfig cfg, String modelId) {
    final upstream = resolveApiModelId(cfg, modelId);
    return SeedanceModels.familyFromCandidates(<String?>[
      upstream,
      modelId,
      _displayName(cfg, modelId),
    ]);
  }

  /// Whether [modelId] on [cfg] is a video-output model.
  static bool isVideoOutputModel(ProviderConfig cfg, String modelId) {
    if (!cfg.enabled) return false;
    if (_apiKind(cfg) != ProviderKind.openai) return false;
    if (!cfg.isModelEnabled(modelId)) return false;
    final protocol = explicitProtocol(cfg, modelId);
    final hostAllowed = isArkHost(cfg);
    if (protocol != null && protocol != kVideoProtocolArk) return false;
    if (protocol != kVideoProtocolArk && !hostAllowed) return false;
    return seedanceFamily(cfg, modelId) != null;
  }

  /// Capabilities for a video-output model, or null when it is not one.
  static VideoModelCapabilities? capabilitiesFor(
    ProviderConfig cfg,
    String modelId,
  ) {
    if (!isVideoOutputModel(cfg, modelId)) return null;
    final family = seedanceFamily(cfg, modelId);
    if (family == null) return null;
    return SeedanceModels.capabilitiesForFamily(family);
  }

  /// Provider-aware key used to pass the precomputed set into the model picker
  /// isolate (the isolate cannot run host/override resolution).
  static String modelKey(String providerId, String modelId) =>
      '$providerId::$modelId';

  /// Precomputes the set of video-output model keys for a set of configs.
  static Set<String> videoOutputModelKeys(Iterable<ProviderConfig> configs) {
    final out = <String>{};
    for (final cfg in configs) {
      if (!cfg.enabled) continue;
      for (final modelId in cfg.enabledModels) {
        if (isVideoOutputModel(cfg, modelId)) {
          out.add(modelKey(cfg.id, modelId));
        }
      }
    }
    return out;
  }

  /// True when the model name parses as Seedance, the provider is not an Ark
  /// host, and no explicit protocol override is set (UI shows a relay hint).
  static bool shouldShowRelayHint(ProviderConfig cfg, String modelId) {
    if (isArkHost(cfg)) return false;
    if (explicitProtocol(cfg, modelId) != null) return false;
    return seedanceFamily(cfg, modelId) != null;
  }
}
