import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../providers/settings_provider.dart';
import '../network/dio_http_client.dart';
import 'pricing_cache_store.dart';
import 'pricing_types.dart';
import 'provider_identity.dart';

class PricingHttpResponse {
  const PricingHttpResponse({
    required this.statusCode,
    this.body = '',
    this.etag,
  });

  final int statusCode;
  final String body;
  final String? etag;
}

typedef PricingHttpFetcher = Future<PricingHttpResponse> Function(
  Uri uri,
  Map<String, String> headers,
);

class _TokenRouterEntry {
  const _TokenRouterEntry({
    required this.modelName,
    required this.supported,
    this.reason,
    this.rates,
    this.tiers = const <PriceTier>[],
  });

  final String modelName;
  final bool supported;
  final String? reason;
  final PriceRates? rates;
  final List<PriceTier> tiers;
}

class _TokenRouterData {
  const _TokenRouterData({required this.models, this.fetchedAt});

  final Map<String, _TokenRouterEntry> models;
  final String? fetchedAt;
}

class _OpenRouterEntry {
  const _OpenRouterEntry({
    required this.modelId,
    required this.supported,
    this.reason,
    this.rates,
  });

  final String modelId;
  final bool supported;
  final String? reason;
  final PriceRates? rates;
}

class _OpenRouterData {
  const _OpenRouterData({required this.models, this.fetchedAt});

  final Map<String, _OpenRouterEntry> models;
  final String? fetchedAt;
}

/// Public pricing-catalog service (TokenRouter / OpenRouter official public
/// endpoints). Never attaches API keys or user data. The in-memory maps are
/// read synchronously while parsing responses; misses fall back to unknown.
class PricingService {
  PricingService({
    Future<Directory?> Function()? cacheDirectoryLoader,
    PricingHttpFetcher? tokenRouterFetcher,
    PricingHttpFetcher? openRouterFetcher,
  }) : tokenRouterStore = PricingCacheStore(
         fileName: 'tokenrouter_v1.json',
         schemaVersion: 1,
         cacheDirectoryLoader: cacheDirectoryLoader,
       ),
       openRouterStore = PricingCacheStore(
         fileName: 'openrouter_v1.json',
         schemaVersion: 1,
         cacheDirectoryLoader: cacheDirectoryLoader,
       ),
       _tokenRouterFetcher = tokenRouterFetcher,
       _openRouterFetcher = openRouterFetcher {
    PricingCacheStore.registerMemoryClearHook(invalidateMemory);
  }

  static const String tokenRouterSourceUrl =
      'https://api.tokenrouter.com/api/pricing';
  static const String openRouterSourceUrl =
      'https://openrouter.ai/api/v1/models';
  static const String tokenRouterSource = CostSource.tokenrouterPricing;
  static const String openRouterSource = CostSource.openrouterModels;
  static const Duration cacheTtl = Duration(hours: 24);
  static const Duration requestTimeout = Duration(seconds: 8);

  static PricingService instance = PricingService();

  final PricingCacheStore tokenRouterStore;
  final PricingCacheStore openRouterStore;
  final PricingHttpFetcher? _tokenRouterFetcher;
  final PricingHttpFetcher? _openRouterFetcher;

  _TokenRouterData? _tokenRouter;
  _OpenRouterData? _openRouter;
  DateTime? _tokenRouterFetchedAt;
  DateTime? _openRouterFetchedAt;
  bool _loaded = false;
  Future<void>? _loadInflight;
  Future<void>? _tokenRouterRefreshInflight;
  Future<void>? _openRouterRefreshInflight;

  bool get isLoaded => _loaded;

  void invalidateMemory() {
    _tokenRouter = null;
    _openRouter = null;
    _tokenRouterFetchedAt = null;
    _openRouterFetchedAt = null;
    _loaded = false;
    _loadInflight = null;
    _tokenRouterRefreshInflight = null;
    _openRouterRefreshInflight = null;
  }

  Future<void> ensureLoaded() {
    if (_loaded) return Future<void>.value();
    return _loadInflight ??= _load().whenComplete(() => _loadInflight = null);
  }

  Future<void> _load() async {
    try {
      final tr = await tokenRouterStore.read();
      if (tr != null) {
        final decoded = _decodeTokenRouterData(
          tr.data,
          tr.fetchedAt.toIso8601String(),
        );
        if (decoded != null) {
          _tokenRouter = decoded;
          _tokenRouterFetchedAt = tr.fetchedAt.toUtc();
        }
      }
    } catch (_) {}
    try {
      final or = await openRouterStore.read();
      if (or != null) {
        final decoded = _decodeOpenRouterData(
          or.data,
          or.fetchedAt.toIso8601String(),
        );
        if (decoded != null) {
          _openRouter = decoded;
          _openRouterFetchedAt = or.fetchedAt.toUtc();
        }
      }
    } catch (_) {}
    _loaded = true;
  }

  /// Ensure the relevant public pricing catalog is loaded and refreshed when
  /// stale. Never blocks chat or throws.
  Future<void> prefetchForConfig(ProviderConfig config) async {
    try {
      final identity = PricingProviderIdentity.resolve(config);
      if (identity.kind == PricingProviderKind.tokenRouter) {
        await ensureLoaded();
        final fetched = _tokenRouterFetchedAt;
        if (fetched == null ||
            DateTime.now().toUtc().difference(fetched) >= cacheTtl) {
          final client = _clientForConfig(config);
          try {
            await refreshTokenRouter(client: client);
          } finally {
            client.close();
          }
        }
      } else if (identity.kind == PricingProviderKind.openRouter) {
        await ensureLoaded();
        final fetched = _openRouterFetchedAt;
        if (fetched == null ||
            DateTime.now().toUtc().difference(fetched) >= cacheTtl) {
          final client = _clientForConfig(config);
          try {
            await refreshOpenRouter(client: client);
          } finally {
            client.close();
          }
        }
      }
    } catch (_) {
      // Pricing is best-effort UI metadata.
    }
  }

  Future<void> refreshTokenRouter({http.Client? client}) {
    final inflight = _tokenRouterRefreshInflight;
    if (inflight != null) return inflight;
    final future = _refreshTokenRouter(client: client)
        .whenComplete(() => _tokenRouterRefreshInflight = null);
    _tokenRouterRefreshInflight = future;
    return future;
  }

  Future<void> _refreshTokenRouter({http.Client? client}) async {
    try {
      final response = await _fetch(
        Uri.parse(tokenRouterSourceUrl),
        client: client,
        customFetcher: _tokenRouterFetcher,
      );
      if (response.statusCode < 200 || response.statusCode >= 300) return;
      final dynamic decoded;
      try {
        decoded = jsonDecode(response.body);
      } catch (_) {
        return;
      }
      if (decoded is! Map) return;
      final sanitized = _sanitizeTokenRouterPayload(
        decoded.cast<String, dynamic>(),
      );
      if (sanitized == null) return;
      final data = Map<String, dynamic>.from(sanitized);
      final models = data['models'];
      if (models is! Map || models.isEmpty) return;
      final fetchedAt = DateTime.now().toUtc();
      final parsed = _decodeTokenRouterData(data, fetchedAt.toIso8601String());
      if (parsed == null || parsed.models.isEmpty) return;
      // Only overwrite the previous good cache after a complete parse.
      await tokenRouterStore.write(
        sourceUrl: tokenRouterSourceUrl,
        fetchedAt: fetchedAt,
        data: data,
        etag: response.etag,
      );
      _tokenRouter = parsed;
      _tokenRouterFetchedAt = fetchedAt;
      _loaded = true;
    } catch (_) {
      // Keep old cache on failure.
    }
  }

  Future<void> refreshOpenRouter({http.Client? client}) {
    final inflight = _openRouterRefreshInflight;
    if (inflight != null) return inflight;
    final future = _refreshOpenRouter(client: client)
        .whenComplete(() => _openRouterRefreshInflight = null);
    _openRouterRefreshInflight = future;
    return future;
  }

  Future<void> _refreshOpenRouter({http.Client? client}) async {
    try {
      final response = await _fetch(
        Uri.parse(openRouterSourceUrl),
        client: client,
        customFetcher: _openRouterFetcher,
      );
      if (response.statusCode < 200 || response.statusCode >= 300) return;
      final dynamic decoded;
      try {
        decoded = jsonDecode(response.body);
      } catch (_) {
        return;
      }
      if (decoded is! Map) return;
      final sanitized = _sanitizeOpenRouterPayload(
        decoded.cast<String, dynamic>(),
      );
      if (sanitized == null) return;
      final data = Map<String, dynamic>.from(sanitized);
      final models = data['models'];
      if (models is! Map || models.isEmpty) return;
      final fetchedAt = DateTime.now().toUtc();
      final parsed = _decodeOpenRouterData(data, fetchedAt.toIso8601String());
      if (parsed == null || parsed.models.isEmpty) return;
      await openRouterStore.write(
        sourceUrl: openRouterSourceUrl,
        fetchedAt: fetchedAt,
        data: data,
        etag: response.etag,
      );
      _openRouter = parsed;
      _openRouterFetchedAt = fetchedAt;
      _loaded = true;
    } catch (_) {}
  }

  PriceQuote? tokenRouterQuote(String modelId) {
    final data = _tokenRouter;
    if (data == null) return null;
    final entry = data.models[modelId];
    if (entry == null) return null;
    if (!entry.supported || entry.rates == null) {
      return PriceQuote(
        source: tokenRouterSource,
        modelId: modelId,
        base: const PriceRates(),
        fetchedAt: data.fetchedAt,
        unavailableReason:
            entry.reason ?? CostUnavailableReason.unsupportedPricing,
      );
    }
    return PriceQuote(
      source: tokenRouterSource,
      modelId: modelId,
      base: entry.rates!,
      tiers: entry.tiers,
      fetchedAt: data.fetchedAt,
    );
  }

  PriceQuote? openRouterQuote(String modelId) {
    final data = _openRouter;
    if (data == null) return null;
    final entry = data.models[modelId];
    if (entry == null) return null;
    if (!entry.supported || entry.rates == null) {
      return PriceQuote(
        source: openRouterSource,
        modelId: modelId,
        base: const PriceRates(),
        fetchedAt: data.fetchedAt,
        unavailableReason:
            entry.reason ?? CostUnavailableReason.unsupportedPricing,
      );
    }
    return PriceQuote(
      source: openRouterSource,
      modelId: modelId,
      base: entry.rates!,
      fetchedAt: data.fetchedAt,
    );
  }

  /// Seed sanitized in-memory data directly (tests / offline snapshots).
  bool debugSeedTokenRouterPayload(
    Map<String, dynamic> rawPayload, {
    DateTime? fetchedAt,
  }) {
    final sanitized = _sanitizeTokenRouterPayload(rawPayload);
    if (sanitized == null) return false;
    final data = Map<String, dynamic>.from(sanitized);
    final at = (fetchedAt ?? DateTime.now()).toUtc();
    final parsed = _decodeTokenRouterData(data, at.toIso8601String());
    if (parsed == null || parsed.models.isEmpty) return false;
    _tokenRouter = parsed;
    _tokenRouterFetchedAt = at;
    _loaded = true;
    return true;
  }

  bool debugSeedOpenRouterPayload(
    Map<String, dynamic> rawPayload, {
    DateTime? fetchedAt,
  }) {
    final sanitized = _sanitizeOpenRouterPayload(rawPayload);
    if (sanitized == null) return false;
    final data = Map<String, dynamic>.from(sanitized);
    final at = (fetchedAt ?? DateTime.now()).toUtc();
    final parsed = _decodeOpenRouterData(data, at.toIso8601String());
    if (parsed == null || parsed.models.isEmpty) return false;
    _openRouter = parsed;
    _openRouterFetchedAt = at;
    _loaded = true;
    return true;
  }

  void debugReset() {
    invalidateMemory();
  }

  // ---------------------------------------------------------------------------
  // TokenRouter conversion
  // ---------------------------------------------------------------------------

  Map<String, dynamic>? _sanitizeTokenRouterPayload(Map<String, dynamic> root) {
    final rawData = root['data'];
    if (rawData is! List) return null;
    final models = <String, dynamic>{};
    final rootTiered = root['tiered_pricing'];
    for (final raw in rawData) {
      if (raw is! Map) continue;
      final model = raw.cast<String, dynamic>();
      final modelName = (model['model_name'] ?? model['model'] ?? '')
          .toString()
          .trim();
      if (modelName.isEmpty) continue;

      Map<String, dynamic> entry;
      final quotaRaw = model['quota_type'];
      final quotaType = _asFinite(quotaRaw);
      final modelPrice = _asFinite(model['model_price']);
      final quotaInvalid =
          quotaRaw != null && quotaRaw != '' && quotaType == null;
      final modelPriceInvalid =
          model['model_price'] != null &&
          model['model_price'] != '' &&
          modelPrice == null;
      if (quotaInvalid ||
          modelPriceInvalid ||
          (quotaType != null && quotaType != 0) ||
          (modelPrice != null && modelPrice > 0)) {
        models[modelName] = <String, dynamic>{
          'supported': false,
          'reason': CostUnavailableReason.unsupportedPricing,
        };
        continue;
      }

      final modelRatio = _finiteNonNeg(model['model_ratio']);
      final completionRatio = _finiteNonNeg(model['completion_ratio']);
      if (modelRatio == null || completionRatio == null) {
        models[modelName] = <String, dynamic>{
          'supported': false,
          'reason': CostUnavailableReason.missingPrice,
        };
        continue;
      }
      final multiplier = _groupMultiplier(root, model);
      if (multiplier == null) {
        models[modelName] = <String, dynamic>{
          'supported': false,
          'reason': CostUnavailableReason.unsupportedPricing,
        };
        continue;
      }
      final input = modelRatio * 2 * multiplier;
      final output = input * completionRatio;
      final cacheRatio = model.containsKey('cache_ratio')
          ? _finiteNonNeg(model['cache_ratio'])
          : null;
      final createCacheRatio = model.containsKey('create_cache_ratio')
          ? _finiteNonNeg(model['create_cache_ratio'])
          : null;

      dynamic tierRaw = model['tiered_pricing'];
      if (tierRaw == null && rootTiered is Map) {
        if (rootTiered.containsKey(modelName)) {
          tierRaw = rootTiered[modelName];
        }
      } else if (tierRaw == null && rootTiered is List) {
        final matched = <dynamic>[];
        for (final item in rootTiered) {
          if (item is Map && item['model_name']?.toString() == modelName) {
            matched.add(item);
          }
        }
        if (matched.isNotEmpty) tierRaw = matched;
      }

      List<PriceTier> tiers = const <PriceTier>[];
      if (tierRaw != null) {
        final parsedTiers = _parseTokenRouterTiers(tierRaw, multiplier);
        if (parsedTiers == null) {
          models[modelName] = <String, dynamic>{
            'supported': false,
            'reason': CostUnavailableReason.unsupportedPricing,
          };
          continue;
        }
        tiers = parsedTiers;
      }

      entry = <String, dynamic>{
        'supported': true,
        'rates': <String, dynamic>{
          'input': input,
          'output': output,
          if (cacheRatio != null) 'cache_read': input * cacheRatio,
          if (createCacheRatio != null) 'cache_write': input * createCacheRatio,
        },
        if (tiers.isNotEmpty)
          'tiers': <Map<String, dynamic>>[
            for (final tier in tiers)
              <String, dynamic>{
                'size': tier.size,
                'rates': _ratesToJson(tier.rates),
              },
          ],
      };
      models[modelName] = entry;
    }
    return <String, dynamic>{'models': models};
  }

  double? _groupMultiplier(
    Map<String, dynamic> root,
    Map<String, dynamic> model,
  ) {
    final raw = root['group_ratio'];
    if (raw == null) return 1.0;
    if (raw is! Map) return null;
    final enableRaw = model['enable_groups'];
    final values = <double>[];
    if (enableRaw is List && enableRaw.isNotEmpty) {
      for (final group in enableRaw) {
        final value = _finiteNonNeg(raw[group.toString()]);
        if (value == null) return null;
        values.add(value);
      }
      if (values.isEmpty) return null;
    } else {
      if (raw.isEmpty) return 1.0;
      for (final valueRaw in raw.values) {
        final value = _finiteNonNeg(valueRaw);
        if (value == null) return null;
        values.add(value);
      }
    }
    final first = values.first;
    for (final value in values.skip(1)) {
      if ((value - first).abs() > 1e-9) return null;
    }
    return first;
  }

  List<PriceTier>? _parseTokenRouterTiers(dynamic raw, double multiplier) {
    dynamic listRaw = raw;
    if (raw is Map) {
      if (raw.isEmpty) return const <PriceTier>[];
      listRaw = raw['tiers'];
      if (listRaw == null) listRaw = <dynamic>[raw];
    }
    if (listRaw is! List) return null;
    if (listRaw.isEmpty) return const <PriceTier>[];
    final tiers = <PriceTier>[];
    for (final item in listRaw) {
      if (item is! Map) return null;
      final map = item.cast<String, dynamic>();
      final tierMap = map['tier'];
      final sizeRaw =
          map['threshold'] ??
          map['size'] ??
          map['min_tokens'] ??
          map['context'] ??
          (tierMap is Map ? tierMap['size'] : null);
      if (sizeRaw is! num || sizeRaw <= 0) return null;
      final int size = sizeRaw.toInt();
      PriceRates? rates;
      if (map.containsKey('model_ratio') ||
          map.containsKey('completion_ratio')) {
        final mr = _finiteNonNeg(map['model_ratio']);
        final cr = _finiteNonNeg(map['completion_ratio']);
        if (mr == null || cr == null) return null;
        final input = mr * 2 * multiplier;
        final output = input * cr;
        final cacheRatio = map.containsKey('cache_ratio')
            ? _finiteNonNeg(map['cache_ratio'])
            : null;
        final createCacheRatio = map.containsKey('create_cache_ratio')
            ? _finiteNonNeg(map['create_cache_ratio'])
            : null;
        rates = PriceRates(
          input: input,
          output: output,
          cacheRead: cacheRatio != null ? input * cacheRatio : null,
          cacheWrite: createCacheRatio != null
              ? input * createCacheRatio
              : null,
        );
      } else if (map.containsKey('input') || map.containsKey('output')) {
        final input = _finiteNonNeg(map['input']);
        final output = _finiteNonNeg(map['output']);
        if (input == null || output == null) return null;
        rates = PriceRates(
          input: input,
          output: output,
          cacheRead: map.containsKey('cache_read')
              ? _finiteNonNeg(map['cache_read'])
              : null,
          cacheWrite: map.containsKey('cache_write')
              ? _finiteNonNeg(map['cache_write'])
              : null,
        );
      } else {
        return null;
      }
      tiers.add(PriceTier(size: size, rates: rates));
    }
    tiers.sort((a, b) => a.size.compareTo(b.size));
    return tiers;
  }

  _TokenRouterData? _decodeTokenRouterData(
    Map<String, dynamic> data,
    String? fetchedAt,
  ) {
    final rawModels = data['models'];
    if (rawModels is! Map) return null;
    final models = <String, _TokenRouterEntry>{};
    for (final entry in rawModels.entries) {
      final modelName = entry.key.toString();
      if (entry.value is! Map) continue;
      final map = (entry.value as Map).cast<String, dynamic>();
      final supported = map['supported'] == true;
      final reason = CostUnavailableReason.tryParse(map['reason']);
      PriceRates? rates;
      final rawRates = map['rates'];
      if (rawRates is Map) {
        rates = PriceRates(
          input: _finiteNonNeg(rawRates['input']),
          output: _finiteNonNeg(rawRates['output']),
          cacheRead: _finiteNonNeg(rawRates['cache_read']),
          cacheWrite: _finiteNonNeg(rawRates['cache_write']),
        );
      }
      final tiers = <PriceTier>[];
      final rawTiers = map['tiers'];
      if (rawTiers is List) {
        for (final tier in rawTiers) {
          if (tier is! Map) continue;
          final size = _asFinite(tier['size']);
          final rawRates = tier['rates'];
          if (size == null || size <= 0 || rawRates is! Map) continue;
          final tierRates = PriceRates(
            input: _finiteNonNeg(rawRates['input']),
            output: _finiteNonNeg(rawRates['output']),
            cacheRead: _finiteNonNeg(rawRates['cache_read']),
            cacheWrite: _finiteNonNeg(rawRates['cache_write']),
          );
          if (tierRates.isEmpty) continue;
          tiers.add(PriceTier(size: size.toInt(), rates: tierRates));
        }
        tiers.sort((a, b) => a.size.compareTo(b.size));
      }
      models[modelName] = _TokenRouterEntry(
        modelName: modelName,
        supported: supported && rates != null && !rates.isEmpty,
        reason: reason,
        rates: supported ? rates : null,
        tiers: tiers,
      );
    }
    return _TokenRouterData(models: models, fetchedAt: fetchedAt);
  }

  // ---------------------------------------------------------------------------
  // OpenRouter models pricing (fallback only when usage.cost is absent)
  // ---------------------------------------------------------------------------

  Map<String, dynamic>? _sanitizeOpenRouterPayload(Map<String, dynamic> root) {
    final rawData = root['data'];
    if (rawData is! List) return null;
    final models = <String, dynamic>{};
    const allowed = <String>{
      'prompt',
      'completion',
      'input_cache_read',
      'input_cache_write',
    };
    for (final raw in rawData) {
      if (raw is! Map) continue;
      final item = raw.cast<String, dynamic>();
      final id = item['id']?.toString().trim() ?? '';
      if (id.isEmpty) continue;
      final pricingRaw = item['pricing'];
      if (pricingRaw is! Map) {
        models[id] = <String, dynamic>{
          'supported': false,
          'reason': CostUnavailableReason.missingPrice,
        };
        continue;
      }
      var unsupported = false;
      for (final entry in pricingRaw.entries) {
        final key = entry.key.toString();
        if (allowed.contains(key)) continue;
        final parsed = _asFinite(entry.value);
        if (parsed != null) {
          if (parsed.abs() > 0) unsupported = true;
        } else {
          final text = entry.value?.toString().trim() ?? '';
          if (text.isNotEmpty && text != '0' && text != '-0') {
            unsupported = true;
          }
        }
      }
      if (unsupported) {
        models[id] = <String, dynamic>{
          'supported': false,
          'reason': CostUnavailableReason.unsupportedPricing,
        };
        continue;
      }
      final prompt = _parseOpenRouterPrice(pricingRaw['prompt']);
      final completion = _parseOpenRouterPrice(pricingRaw['completion']);
      final cacheRead = pricingRaw.containsKey('input_cache_read')
          ? _parseOpenRouterPrice(pricingRaw['input_cache_read'])
          : const _OpenRouterRate(value: null, invalid: false);
      final cacheWrite = pricingRaw.containsKey('input_cache_write')
          ? _parseOpenRouterPrice(pricingRaw['input_cache_write'])
          : const _OpenRouterRate(value: null, invalid: false);
      if (prompt.invalid ||
          completion.invalid ||
          cacheRead.invalid ||
          cacheWrite.invalid) {
        models[id] = <String, dynamic>{
          'supported': false,
          'reason': CostUnavailableReason.unsupportedPricing,
        };
        continue;
      }
      if (prompt.value == null || completion.value == null) {
        models[id] = <String, dynamic>{
          'supported': false,
          'reason': CostUnavailableReason.missingPrice,
        };
        continue;
      }
      models[id] = <String, dynamic>{
        'supported': true,
        'rates': <String, dynamic>{
          'input': prompt.value! * 1000000,
          'output': completion.value! * 1000000,
          if (cacheRead.value != null) 'cache_read': cacheRead.value! * 1000000,
          if (cacheWrite.value != null)
            'cache_write': cacheWrite.value! * 1000000,
        },
      };
    }
    return <String, dynamic>{'models': models};
  }

  _OpenRouterData? _decodeOpenRouterData(
    Map<String, dynamic> data,
    String? fetchedAt,
  ) {
    final rawModels = data['models'];
    if (rawModels is! Map) return null;
    final models = <String, _OpenRouterEntry>{};
    for (final entry in rawModels.entries) {
      final id = entry.key.toString();
      if (entry.value is! Map) continue;
      final map = (entry.value as Map).cast<String, dynamic>();
      final supported = map['supported'] == true;
      final reason = CostUnavailableReason.tryParse(map['reason']);
      PriceRates? rates;
      final rawRates = map['rates'];
      if (rawRates is Map) {
        rates = PriceRates(
          input: _finiteNonNeg(rawRates['input']),
          output: _finiteNonNeg(rawRates['output']),
          cacheRead: _finiteNonNeg(rawRates['cache_read']),
          cacheWrite: _finiteNonNeg(rawRates['cache_write']),
        );
      }
      models[id] = _OpenRouterEntry(
        modelId: id,
        supported: supported && rates != null && !rates.isEmpty,
        reason: reason,
        rates: supported ? rates : null,
      );
    }
    return _OpenRouterData(models: models, fetchedAt: fetchedAt);
  }

  // ---------------------------------------------------------------------------
  // Fetch helpers
  // ---------------------------------------------------------------------------

  Future<PricingHttpResponse> _fetch(
    Uri uri, {
    http.Client? client,
    PricingHttpFetcher? customFetcher,
  }) async {
    final headers = <String, String>{'Accept': 'application/json'};
    if (customFetcher != null && client == null) {
      return customFetcher(uri, headers).timeout(requestTimeout);
    }
    final owned = client == null;
    final actual = client ?? DioHttpClient();
    try {
      final response = await actual
          .get(uri, headers: headers)
          .timeout(requestTimeout);
      return PricingHttpResponse(
        statusCode: response.statusCode,
        body: response.body,
        etag: response.headers['etag'],
      );
    } finally {
      if (owned) actual.close();
    }
  }

  http.Client _clientForConfig(ProviderConfig config) {
    final enabled = config.proxyEnabled == true;
    final host = (config.proxyHost ?? '').trim();
    final portStr = (config.proxyPort ?? '').trim();
    final user = (config.proxyUsername ?? '').trim();
    final pass = (config.proxyPassword ?? '').trim();
    if (enabled && host.isNotEmpty && portStr.isNotEmpty) {
      final port = int.tryParse(portStr) ?? 8080;
      return DioHttpClient(
        proxy: NetworkProxyConfig(
          enabled: true,
          host: host,
          port: port,
          username: user.isEmpty ? null : user,
          password: pass.isEmpty ? null : pass,
        ),
      );
    }
    return DioHttpClient();
  }
}

class _OpenRouterRate {
  const _OpenRouterRate({required this.value, required this.invalid});

  final double? value;
  final bool invalid;
}

_OpenRouterRate _parseOpenRouterPrice(Object? raw) {
  if (raw == null) return const _OpenRouterRate(value: null, invalid: false);
  final parsed = _asFinite(raw);
  if (parsed == null || parsed < 0) {
    return const _OpenRouterRate(value: null, invalid: true);
  }
  return _OpenRouterRate(value: parsed, invalid: false);
}

double? _asFinite(Object? value) {
  double? parsed;
  if (value is num) {
    parsed = value.toDouble();
  } else if (value is String) {
    parsed = double.tryParse(value.trim());
  }
  if (parsed == null || !parsed.isFinite) return null;
  return parsed;
}

double? _finiteNonNeg(Object? value) {
  final parsed = _asFinite(value);
  if (parsed == null || parsed < 0) return null;
  return parsed;
}

Map<String, dynamic> _ratesToJson(PriceRates rates) => <String, dynamic>{
  if (rates.input != null) 'input': rates.input,
  if (rates.output != null) 'output': rates.output,
  if (rates.cacheRead != null) 'cache_read': rates.cacheRead,
  if (rates.cacheWrite != null) 'cache_write': rates.cacheWrite,
};

/// Models.dev provider keys allowed to retain/use pricing data.
const Set<String> kModelsDevDirectProviderIds = <String>{
  'openai',
  'anthropic',
  'google',
  'mistral',
  'xai',
};
