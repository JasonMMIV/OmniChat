// models.dev catalog: parsed in-memory index and lookup ladder.
//
// Pure Dart (no Flutter imports) so the compaction/trimming layer can depend
// on it. The loading/caching/fetching side lives in `model_catalog_service.dart`.
//
// Lookup is exact (no fuzzy matching) in this order:
//   1. provider id + model id
//   2. provider host (from models.dev `provider.api`) + model id
//   3. global model id
//   4. `canonical_model_id`
//   5. normalized model id candidates (lowercase, vendor/provider prefix and
//      `:variant` suffix stripped; whitespace/underscore folded to `-` and a
//      trailing `-free` routing tag removed)
// A miss returns `null` — callers then fall back to their own rules.
library;

import 'dart:convert' as convert;

import '../pricing/pricing_types.dart';

/// One provider-model entry from the catalog, reduced to the fields OmniChat
/// consumes.
class CatalogModel {
  const CatalogModel({
    required this.modelId,
    required this.providerId,
    this.context,
    this.input,
    this.output,
    this.imageInput = false,
    this.imageOutput = false,
    this.inputModalities = const <String>{},
    this.toolCall,
    this.reasoning,
    this.temperatureSupported,
    this.interleaved = false,
    this.interleavedField,
    this.efforts = const <String>{},
    this.hasToggle = false,
    this.budgetMin,
    this.budgetMax,
    this.pricing,
  });

  final String modelId;
  final String providerId;

  /// `limit.context` — total declared window (null when unknown).
  final int? context;

  /// `limit.input` — input cap; the compaction window prefers this.
  final int? input;

  /// `limit.output` — declared max output tokens.
  final int? output;

  final bool imageInput;
  final bool imageOutput;

  /// Raw `modalities.input` values (`text` / `image` / `audio` / `video` /
  /// `pdf`). Kept as strings because this library is intentionally pure Dart
  /// and must not import the provider layer's `Modality` enum (it would form
  /// a cycle). `ModelRegistry` maps these into `Modality`.
  final Set<String> inputModalities;

  /// `tool_call` / `reasoning`: `null` means the catalog has no opinion
  /// (unknown), which is different from an explicit `false`.
  final bool? toolCall;
  final bool? reasoning;

  /// models.dev `temperature`: whether the model accepts temperature/top_p.
  /// `null` means the catalog has no opinion.
  final bool? temperatureSupported;

  /// `interleaved` present at all (bool true or an object).
  final bool interleaved;

  /// Named replay field when the catalog publishes one
  /// (`reasoning_content` / `reasoning_details`).
  final String? interleavedField;

  /// Effort tiers published under `reasoning_options[type=effort]`. Empty
  /// means "unknown", never "no reasoning".
  final Set<String> efforts;

  /// `reasoning_options[type=toggle]` present.
  final bool hasToggle;

  /// `reasoning_options[type=budget_tokens]` bounds (informational only).
  final int? budgetMin;
  final int? budgetMax;

  /// Published models.dev pricing (direct official providers only).
  final ModelPricing? pricing;

  /// Output reserve used by the compaction trigger.
  int? get effectiveInputWindow => input ?? context;
}

class _ProviderEntry {
  _ProviderEntry(this.providerId, this.apiHost);

  final String providerId;
  final String apiHost;
  final Map<String, CatalogModel> models = <String, CatalogModel>{};
}

class ModelCatalog {
  ModelCatalog._({
    required Map<String, _ProviderEntry> byProviderId,
    required Map<String, List<CatalogModel>> byModelId,
    required Map<String, CatalogModel> byCanonicalId,
    required Map<String, List<CatalogModel>> byNormalizedId,
    required Map<String, String> providerByHost,
  }) : _byProviderId = byProviderId,
       _byModelId = byModelId,
       _byCanonicalId = byCanonicalId,
       _byNormalizedId = byNormalizedId,
       _providerByHost = providerByHost;

  /// Active catalog. `null` until [loadFromJsonString] (or a test) sets it.
  ///
  /// Assignments notify [addInstallListener] callbacks — the usage ring uses
  /// this to recompute when a cold-start load or a background refresh lands
  /// after its first snapshot.
  static ModelCatalog? get instance => _instance;
  static set instance(ModelCatalog? value) {
    _instance = value;
    for (final listener in List<void Function()>.of(_installListeners)) {
      try {
        listener();
      } catch (_) {
        // Best-effort: a broken listener must not block the catalog install.
      }
    }
  }

  static ModelCatalog? _instance;
  static final List<void Function()> _installListeners = <void Function()>[];

  /// Register a callback invoked whenever [instance] is replaced.
  ///
  /// Duplicate registrations are ignored; [removeInstallListener] removes the
  /// first match. Kept Flutter-free on purpose (this file is pure Dart).
  static void addInstallListener(void Function() listener) {
    if (!_installListeners.contains(listener)) {
      _installListeners.add(listener);
    }
  }

  static void removeInstallListener(void Function() listener) {
    _installListeners.remove(listener);
  }

  final Map<String, _ProviderEntry> _byProviderId;
  final Map<String, List<CatalogModel>> _byModelId;
  final Map<String, CatalogModel> _byCanonicalId;
  final Map<String, List<CatalogModel>> _byNormalizedId;
  final Map<String, String> _providerByHost;

  /// Known provider ids (models.dev keys, lowercase).
  Iterable<String> get providerIds => _byProviderId.keys;

  /// Parse [json] and install it as [instance].
  static void loadFromJsonString(String json) {
    instance = fromJsonString(json);
  }

  /// Drop the active catalog (used by startup failure paths and tests).
  static void debugReset() {
    instance = null;
  }

  /// Parse a pruned snapshot/refresh payload without touching [instance].
  static ModelCatalog fromJsonString(String json) {
    final decoded = jsonDecodeCatalog(json);
    return _build(decoded);
  }

  /// Build a catalog from an already-decoded provider map without touching
  /// [instance]. Used by the single-pass merged load (decode + merge + index
  /// all happen inside one background isolate).
  static ModelCatalog fromJson(Map<String, dynamic> json) => _build(json);

  static ModelCatalog _build(Map<String, dynamic> root) {
    final byProviderId = <String, _ProviderEntry>{};
    final byModelId = <String, List<CatalogModel>>{};
    final byCanonicalId = <String, CatalogModel>{};
    final byNormalizedId = <String, List<CatalogModel>>{};
    final providerByHost = <String, String>{};

    final providerKeys = root.keys.toList()..sort();
    for (final providerKey in providerKeys) {
      final providerRaw = root[providerKey];
      if (providerRaw is! Map) continue;
      final providerId = providerKey.trim().toLowerCase();
      if (providerId.isEmpty) continue;
      final apiRaw = providerRaw['api'];
      final host = apiRaw is String ? normalizeHost(apiRaw) : '';
      final entry = _ProviderEntry(providerId, host);
      if (host.isNotEmpty && !providerByHost.containsKey(host)) {
        providerByHost[host] = providerId;
      }

      final modelsRaw = providerRaw['models'];
      if (modelsRaw is! Map) {
        byProviderId[providerId] = entry;
        continue;
      }

      final modelKeys = modelsRaw.keys.map((e) => e.toString()).toList()
        ..sort();
      for (final modelKey in modelKeys) {
        final modelRaw = modelsRaw[modelKey];
        if (modelRaw is! Map) continue;
        final modelId = modelKey.trim();
        if (modelId.isEmpty) continue;
        final model = _parseModel(modelId, providerId, modelRaw);
        if (model == null) continue;
        entry.models[modelId.toLowerCase()] = model;
        (byModelId[modelId.toLowerCase()] ??= <CatalogModel>[]).add(model);
        // Index every conservative alias so an id written with spaces,
        // underscores, a `-free` tag or a vendor prefix can still hit this
        // entry.
        for (final candidate in normalizedModelIdCandidates(modelId)) {
          final list = byNormalizedId[candidate] ??= <CatalogModel>[];
          if (!list.contains(model)) list.add(model);
        }
        final canonicalRaw = modelRaw['canonical_model_id'];
        if (canonicalRaw is String && canonicalRaw.trim().isNotEmpty) {
          final key = canonicalRaw.trim().toLowerCase();
          byCanonicalId.putIfAbsent(key, () => model);
          for (final candidate in normalizedModelIdCandidates(canonicalRaw)) {
            final list = byNormalizedId[candidate] ??= <CatalogModel>[];
            if (!list.contains(model)) list.add(model);
          }
        }
      }
      byProviderId[providerId] = entry;
    }

    return ModelCatalog._(
      byProviderId: byProviderId,
      byModelId: byModelId,
      byCanonicalId: byCanonicalId,
      byNormalizedId: byNormalizedId,
      providerByHost: providerByHost,
    );
  }

  static CatalogModel? _parseModel(String modelId, String providerId, Map raw) {
    int? readInt(Object? value) =>
        value is num && value > 0 ? value.toInt() : null;

    final limitRaw = raw['limit'];
    final limit = limitRaw is Map ? limitRaw : const <String, dynamic>{};

    final modalitiesRaw = raw['modalities'];
    final modalities = modalitiesRaw is Map
        ? modalitiesRaw
        : const <String, dynamic>{};
    final inputRaw = modalities['input'];
    final outputRaw = modalities['output'];
    final inputModalities = inputRaw is List
        ? inputRaw.map((e) => e.toString().toLowerCase()).toSet()
        : const <String>{};
    final outputModalities = outputRaw is List
        ? outputRaw.map((e) => e.toString().toLowerCase()).toSet()
        : const <String>{};

    var interleaved = false;
    String? interleavedField;
    final interleavedRaw = raw['interleaved'];
    if (interleavedRaw is bool) {
      interleaved = interleavedRaw;
    } else if (interleavedRaw is Map) {
      interleaved = true;
      final field = interleavedRaw['field'];
      if (field is String && field.trim().isNotEmpty) {
        interleavedField = field.trim();
      }
    }

    var efforts = const <String>{};
    var hasToggle = false;
    int? budgetMin;
    int? budgetMax;
    final optionsRaw = raw['reasoning_options'];
    if (optionsRaw is List) {
      final collected = <String>{};
      for (final option in optionsRaw) {
        if (option is! Map) continue;
        switch (option['type']) {
          case 'effort':
            final values = option['values'];
            if (values is List) {
              for (final v in values) {
                final value = v.toString().trim().toLowerCase();
                if (value.isNotEmpty) collected.add(value);
              }
            }
          case 'toggle':
            hasToggle = true;
          case 'budget_tokens':
            final min = option['min'];
            final max = option['max'];
            if (min is num && min > 0) budgetMin = min.toInt();
            if (max is num && max > 0) budgetMax = max.toInt();
        }
      }
      efforts = collected;
    }

    final temperatureRaw = raw['temperature'];

    return CatalogModel(
      modelId: modelId,
      providerId: providerId,
      context: readInt(limit['context']),
      input: readInt(limit['input']),
      output: readInt(limit['output']),
      imageInput: inputModalities.contains('image'),
      imageOutput: outputModalities.contains('image'),
      inputModalities: inputModalities,
      toolCall: raw['tool_call'] is bool ? raw['tool_call'] as bool : null,
      reasoning: raw['reasoning'] is bool ? raw['reasoning'] as bool : null,
      temperatureSupported: temperatureRaw is bool ? temperatureRaw : null,
      interleaved: interleaved,
      interleavedField: interleavedField,
      efforts: efforts,
      hasToggle: hasToggle,
      budgetMin: budgetMin,
      budgetMax: budgetMax,
      pricing: raw['cost'] is Map
          ? ModelPricing.fromModelsDevCost(raw['cost'] as Map)
          : null,
    );
  }

  /// Exact-then-alias lookup. Provider hints narrow the match so a proxy's
  /// variant of a model can differ from the canonical entry.
  CatalogModel? lookup({
    String? providerId,
    String? host,
    required String modelId,
  }) {
    final id = modelId.trim().toLowerCase();
    if (id.isEmpty) return null;

    final pid = providerId?.trim().toLowerCase();
    if (pid != null && pid.isNotEmpty) {
      final viaProvider = _byProviderId[pid]?.models[id];
      if (viaProvider != null) return viaProvider;
    }

    final normalizedHost = normalizeHost(host);
    if (normalizedHost.isNotEmpty) {
      final providerKey = _providerByHost[normalizedHost];
      if (providerKey != null) {
        final viaHost = _byProviderId[providerKey]?.models[id];
        if (viaHost != null) return viaHost;
      }
    }

    final global = _byModelId[id];
    if (global != null && global.isNotEmpty) return global.first;

    final canonical = _byCanonicalId[id];
    if (canonical != null) return canonical;

    for (final candidate in normalizedModelIdCandidates(id)) {
      final normalized = _byNormalizedId[candidate];
      if (normalized != null && normalized.isNotEmpty) return normalized.first;
    }

    return null;
  }

  bool hasModel(String modelId) {
    final id = modelId.trim().toLowerCase();
    if (id.isEmpty) return false;
    if (_byModelId.containsKey(id) || _byCanonicalId.containsKey(id)) {
      return true;
    }
    for (final candidate in normalizedModelIdCandidates(id)) {
      if (_byNormalizedId.containsKey(candidate)) return true;
    }
    return false;
  }

  /// Strict pricing lookup for direct official providers only.
  ///
  /// Deliberately does NOT use the lookup ladder (host/global/canonical/
  /// normalized aliases): aggregator models must never match a first-party
  /// price entry. Provider id is trimmed/lowercased and model id lowercased;
  /// no fuzzy matching.
  CatalogModel? pricingForExact({
    required String providerId,
    required String modelId,
  }) {
    final pid = providerId.trim().toLowerCase();
    if (!_directPricingProviders.contains(pid)) return null;
    final id = modelId.trim().toLowerCase();
    if (id.isEmpty) return null;
    final entry = _byProviderId[pid];
    if (entry == null) return null;
    return entry.models[id];
  }

  /// Compaction window: `limit.input` (input cap) wins over `limit.context`.
  int? windowTokens(String modelId, {String? providerId, String? host}) {
    final model = lookup(providerId: providerId, host: host, modelId: modelId);
    return model?.effectiveInputWindow;
  }

  int? outputTokens(String modelId, {String? providerId, String? host}) =>
      lookup(providerId: providerId, host: host, modelId: modelId)?.output;

  Set<String> efforts(String modelId, {String? providerId, String? host}) =>
      lookup(providerId: providerId, host: host, modelId: modelId)?.efforts ??
      const <String>{};

  /// All models for a provider (used by tests and diagnostics).
  int get modelCount =>
      _byModelId.values.fold(0, (sum, list) => sum + list.length);

  int get providerCount => _byProviderId.length;
}

/// Normalize a base URL / host into a comparable host:
/// lowercase, no scheme/path/port, `api.` and `www.` prefixes removed.
String normalizeHost(String? raw) {
  var host = (raw ?? '').trim().toLowerCase();
  if (host.isEmpty) return '';
  if (host.contains('://')) {
    try {
      host = Uri.parse(host).host.toLowerCase();
    } catch (_) {
      return '';
    }
  }
  final slash = host.indexOf('/');
  if (slash >= 0) host = host.substring(0, slash);
  if (host.startsWith('[')) {
    final close = host.indexOf(']');
    if (close > 0) host = host.substring(0, close + 1);
  } else {
    final colon = host.lastIndexOf(':');
    if (colon > 0) host = host.substring(0, colon);
  }
  for (final prefix in const ['api.', 'www.']) {
    if (host.startsWith(prefix)) {
      host = host.substring(prefix.length);
      break;
    }
  }
  return host;
}

/// Lowercased path of a base URL, tolerating a missing scheme.
String _catalogUrlPath(String? raw) {
  final value = (raw ?? '').trim();
  if (value.isEmpty) return '';
  var uri = Uri.tryParse(value);
  if (uri == null || uri.host.isEmpty) {
    uri = Uri.tryParse('https://$value');
  }
  return (uri?.path ?? '').toLowerCase();
}

/// Normalize a model id for step 5 of the lookup ladder. Only one vendor/
/// provider prefix is stripped; deeper paths stay intact.
String normalizeModelId(String? raw) {
  var id = (raw ?? '').trim().toLowerCase();
  if (id.isEmpty) return '';
  final colon = id.lastIndexOf(':');
  if (colon > 0) id = id.substring(0, colon);
  final slash = id.indexOf('/');
  if (slash > 0) id = id.substring(slash + 1);
  // Only strip a provider prefix (`openai.`, `anthropic.`), never a version
  // dot: `gpt-5.5` and `claude-sonnet-4.5` must survive intact, otherwise
  // their normalized form collapses to a bare minor version and matches an
  // unrelated model.
  final dot = id.indexOf('.');
  if (dot > 0 && dot + 1 < id.length) {
    final prefix = id.substring(0, dot);
    if (_providerPrefixPattern.hasMatch(prefix)) {
      id = id.substring(dot + 1);
    }
  }
  return id;
}

/// A dot prefix is only a provider name when it has no digits (`openai.`, not
/// the version dot in `gpt-5.5`).
final RegExp _providerPrefixPattern = RegExp(r'^[a-z][a-z_-]*$');

/// Conservative aliases for step 5 of the lookup ladder.
///
/// Starts with [normalizeModelId], then folds whitespace/underscores to `-`
/// (`Muse Ember 1.1` → `muse-ember-1.1`) and drops a trailing `-free` routing
/// tag. Version dots are never touched, and trailing ISO dates are kept
/// (different snapshots can have different limits).
List<String> normalizedModelIdCandidates(String? raw) {
  final base = normalizeModelId(raw);
  if (base.isEmpty) return const <String>[];
  final out = <String>{base};
  final dashed = base.replaceAll(RegExp(r'[\s_]+'), '-');
  if (dashed.isNotEmpty) out.add(dashed);
  for (final candidate in out.toList()) {
    final noFree = candidate.replaceFirst(RegExp(r'-free$'), '');
    if (noFree.isNotEmpty) out.add(noFree);
  }
  return out.toList();
}

/// Resolve a provider config's identifiers to a models.dev provider id.
///
/// `ProviderConfig.id` is a user-defined key and `providerType` is only a
/// transport kind, so neither is guaranteed to be a models.dev id. Order:
/// explicit id/name match → base URL host match → transport default.
String? resolveCatalogProviderId({
  String? providerId,
  String? providerName,
  String? host,
  String? providerType,
  String? baseUrl,
}) {
  final catalog = ModelCatalog.instance;
  if (catalog == null) return null;

  bool known(String? value) {
    final key = (value ?? '').trim().toLowerCase();
    return key.isNotEmpty && catalog._byProviderId.containsKey(key);
  }

  final pid = (providerId ?? '').trim().toLowerCase();
  if (known(pid)) return pid;
  final pname = (providerName ?? '').trim().toLowerCase();
  if (known(pname)) return pname;
  final normalizedHost = normalizeHost(host ?? baseUrl);
  // Both OpenCode providers publish the same host; only the base path tells
  // Zen (`/zen/v1`) and Go (`/zen/go/v1`) apart.
  if (normalizedHost == 'opencode.ai') {
    final path = _catalogUrlPath(baseUrl);
    final go = path.contains('/go/') || path.endsWith('/go');
    final preferred = go ? 'opencode-go' : 'opencode';
    if (known(preferred)) return preferred;
    if (known('opencode')) return 'opencode';
  }
  if (normalizedHost.isNotEmpty) {
    final viaHost = catalog._providerByHost[normalizedHost];
    if (viaHost != null) return viaHost;
  }
  switch ((providerType ?? '').trim().toLowerCase()) {
    case 'openai':
      return known('openai') ? 'openai' : null;
    case 'claude':
      return known('anthropic') ? 'anthropic' : null;
    case 'google':
      return known('google') ? 'google' : null;
    default:
      return null;
  }
}

/// Keep only the requested provider entries from a catalog payload.
String filterCatalogProviders(String rawJson, Set<String> providerIds) {
  final decoded = jsonDecodeCatalog(rawJson);
  final wanted = <String>{
    for (final id in providerIds)
      if (id.trim().isNotEmpty) id.trim().toLowerCase(),
  };
  if (wanted.isEmpty) return '{}';
  final kept = <String, dynamic>{};
  for (final entry in decoded.entries) {
    final key = entry.key.trim().toLowerCase();
    if (!wanted.contains(key) || entry.value is! Map) continue;
    kept[key] = entry.value;
  }
  return convert.jsonEncode(kept);
}

/// Ensure [alias] exists by copying [source]'s provider entry when missing.
///
/// OpenCode's catalog currently ships both `opencode` and `opencode-go`; this
/// keeps the Zen lookup working if upstream ever drops the `opencode` key.
String ensureCatalogProviderAlias(
  String json, {
  required String alias,
  required String source,
}) {
  final aliasKey = alias.trim().toLowerCase();
  final sourceKey = source.trim().toLowerCase();
  if (aliasKey.isEmpty || sourceKey.isEmpty) return json;
  final decoded = jsonDecodeCatalog(json);
  if (decoded.containsKey(aliasKey)) return json;
  final sourceValue = decoded[sourceKey];
  if (sourceValue is! Map) return json;
  return convert.jsonEncode(<String, dynamic>{
    ...decoded,
    aliasKey: sourceValue,
  });
}

/// Merge [overlayJson] provider/model entries over [baseJson].
///
/// Overlay models win by case-insensitive id; base-only models are retained.
/// Provider-level fields from the overlay win when present.
String mergeCatalogJson(String baseJson, String overlayJson) {
  return convert.jsonEncode(
    mergeCatalogMaps(
      jsonDecodeCatalog(baseJson),
      jsonDecodeCatalog(overlayJson),
    ),
  );
}

/// Merge decoded [overlay] provider/model entries over [base].
///
/// Overlay models win by case-insensitive id; base-only models are retained.
/// Provider-level fields from the overlay win when present.
Map<String, dynamic> mergeCatalogMaps(
  Map<String, dynamic> base,
  Map<String, dynamic> overlay,
) {
  final merged = <String, dynamic>{};
  for (final entry in base.entries) {
    merged[entry.key.trim().toLowerCase()] = entry.value;
  }

  for (final entry in overlay.entries) {
    final key = entry.key.trim().toLowerCase();
    if (key.isEmpty || entry.value is! Map) continue;
    final overlayProvider = Map<String, dynamic>.from(entry.value as Map);
    final baseRaw = merged[key];
    if (baseRaw is! Map) {
      merged[key] = overlayProvider;
      continue;
    }
    final baseProvider = Map<String, dynamic>.from(baseRaw);
    final baseModels = baseProvider['models'];
    final overlayModels = overlayProvider['models'];
    final models = <String, dynamic>{};
    if (baseModels is Map) {
      for (final model in baseModels.entries) {
        models[model.key.toString()] = model.value;
      }
    }
    if (overlayModels is Map) {
      final overlayIds = overlayModels.keys
          .map((id) => id.toString().trim().toLowerCase())
          .where((id) => id.isNotEmpty)
          .toSet();
      models.removeWhere(
        (id, _) => overlayIds.contains(id.trim().toLowerCase()),
      );
      for (final model in overlayModels.entries) {
        models[model.key.toString()] = model.value;
      }
    }
    merged[key] = <String, dynamic>{
      ...baseProvider,
      ...overlayProvider,
      if (models.isNotEmpty) 'models': models,
    };
  }
  return merged;
}

Map<String, dynamic> jsonDecodeCatalog(String json) {
  final decoded = convert.jsonDecode(json);
  if (decoded is! Map) return const <String, dynamic>{};
  return decoded.cast<String, dynamic>();
}

/// Prune a raw models.dev `api.json` payload to the fields OmniChat keeps.
///
/// Used by both the runtime refresh path (cache file) and
/// `tool/build_model_catalog.dart` (bundled snapshot) so the two can never
/// diverge. Throws [FormatException] when the payload is not a provider map.
String pruneCatalogJson(String rawJson) {
  final decoded = convert.jsonDecode(rawJson);
  if (decoded is! Map) {
    throw const FormatException('models.dev payload is not a map');
  }
  final providers = <String, dynamic>{};
  final providerKeys = decoded.keys.map((e) => e.toString()).toList()..sort();
  for (final providerKey in providerKeys) {
    final provider = decoded[providerKey];
    if (provider is! Map) continue;
    final models = provider['models'];
    if (models is! Map) continue;
    final keptModels = <String, dynamic>{};
    final modelKeys = models.keys.map((e) => e.toString()).toList()..sort();
    for (final modelKey in modelKeys) {
      final model = models[modelKey];
      if (model is! Map) continue;
      final kept = _pruneModel(
        model,
        keepCost: _directPricingProviders.contains(
          providerKey.trim().toLowerCase(),
        ),
      );
      if (kept.isEmpty) continue;
      keptModels[modelKey] = kept;
    }
    if (keptModels.isEmpty) continue;
    final api = provider['api'];
    providers[providerKey] = <String, dynamic>{
      if (api is String && api.trim().isNotEmpty) 'api': api.trim(),
      'models': keptModels,
    };
  }
  return convert.jsonEncode(providers);
}

const Set<String> _directPricingProviders = <String>{
  'openai',
  'anthropic',
  'google',
  'mistral',
  'xai',
};

Map<String, dynamic> _pruneModel(Map model, {required bool keepCost}) {
  final out = <String, dynamic>{};

  final limit = model['limit'];
  if (limit is Map) {
    final kept = <String, dynamic>{};
    for (final key in const ['context', 'input', 'output']) {
      final value = limit[key];
      if (value is num && value > 0) kept[key] = value.toInt();
    }
    if (kept.isNotEmpty) out['limit'] = kept;
  }

  final modalities = model['modalities'];
  if (modalities is Map) {
    final kept = <String, dynamic>{};
    final input = modalities['input'];
    if (input is List) {
      final values = input.map((e) => e.toString()).toList();
      if (values.isNotEmpty) kept['input'] = values;
    }
    final output = modalities['output'];
    if (output is List) {
      final values = output.map((e) => e.toString()).toList();
      if (values.isNotEmpty) kept['output'] = values;
    }
    if (kept.isNotEmpty) out['modalities'] = kept;
  }

  if (model['tool_call'] is bool) out['tool_call'] = model['tool_call'];
  if (model['reasoning'] is bool) out['reasoning'] = model['reasoning'];
  if (model['temperature'] is bool) out['temperature'] = model['temperature'];

  final interleaved = model['interleaved'];
  if (interleaved is bool) {
    out['interleaved'] = interleaved;
  } else if (interleaved is Map) {
    final field = interleaved['field'];
    out['interleaved'] = <String, dynamic>{
      if (field is String && field.trim().isNotEmpty) 'field': field.trim(),
    };
  }

  final options = model['reasoning_options'];
  if (options is List) {
    final keptOptions = <Map<String, dynamic>>[];
    for (final option in options) {
      if (option is! Map) continue;
      final type = option['type'];
      if (type is! String) continue;
      final kept = <String, dynamic>{'type': type};
      final values = option['values'];
      if (values is List) {
        final strings = values
            .map((e) => e.toString().trim().toLowerCase())
            .where((e) => e.isNotEmpty)
            .toList();
        if (strings.isNotEmpty) kept['values'] = strings;
      }
      final min = option['min'];
      if (min is num) kept['min'] = min.toInt();
      final max = option['max'];
      if (max is num) kept['max'] = max.toInt();
      keptOptions.add(kept);
    }
    if (keptOptions.isNotEmpty) out['reasoning_options'] = keptOptions;
  }

  final canonical = model['canonical_model_id'];
  if (canonical is String && canonical.trim().isNotEmpty) {
    out['canonical_model_id'] = canonical.trim();
  }

  if (keepCost) {
    final costRaw = model['cost'];
    if (costRaw is Map) {
      final keptCost = _pruneCost(costRaw);
      if (keptCost != null) out['cost'] = keptCost;
    }
  }

  return out;
}

Map<String, dynamic>? _pruneCost(Map cost) {
  final out = _pruneCostRates(cost);

  final tiersRaw = cost['tiers'];
  if (tiersRaw is List) {
    final keptTiers = <Map<String, dynamic>>[];
    for (final tier in tiersRaw) {
      if (tier is! Map) continue;
      final tierInfo = tier['tier'];
      if (tierInfo is! Map) continue;
      final type = tierInfo['type'];
      final size = tierInfo['size'];
      if (type != 'context' || size is! num || !size.isFinite || size <= 0) {
        continue;
      }
      final rates = _pruneCostRates(tier);
      if (rates.isEmpty) continue;
      keptTiers.add(<String, dynamic>{
        'tier': <String, dynamic>{'type': 'context', 'size': size},
        ...rates,
      });
    }
    if (keptTiers.isNotEmpty) out['tiers'] = keptTiers;
  }

  final over = cost['context_over_200k'];
  if (over is Map) {
    final kept = _pruneCostRates(over);
    if (kept.isNotEmpty) out['context_over_200k'] = kept;
  }

  return out.isEmpty ? null : out;
}

Map<String, dynamic> _pruneCostRates(Map raw) {
  final out = <String, dynamic>{};
  for (final key in const <String>[
    'input',
    'output',
    'cache_read',
    'cache_write',
    'reasoning',
  ]) {
    final value = raw[key];
    if (value is num && value.isFinite && value >= 0) {
      out[key] = value;
    }
  }
  return out;
}
