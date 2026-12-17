// models.dev catalog lifetime: bundled snapshot, on-disk cache, on-demand
// refresh (plan batch 1 §6).
//
// Load order: memory → fresh cache file → bundled asset. A cache file counts
// as fresh only when its `fetchedAt` is at or after the bundled snapshot
// epoch (`kBundledCatalogEpochMs`); an older cache is dropped in favour of the
// snapshot shipped with the app update. Without a usable snapshot the cache is
// kept. No network call happens inside `ensureLoaded`; refresh is triggered on
// model add/edit (warm), when a provider model list is fetched, or by the home
// page's background freshness check. Failures are silent — the old catalog
// (or the snapshot) stays in use.
//
// Cached ETag/fetchedAt are only valid for a cache-file catalog. When the base
// or overlay loads from the bundled snapshot (missing/corrupt cache, Web, or no
// snapshot), the orphaned prefs are cleared and the next refresh skips
// `If-None-Match`, so a 304 can never pin an old snapshot forever.
//
// OpenCode is layered on top: `models.opencode.ai/api.json` is a
// models.dev-compatible payload with `opencode` / `opencode-go` providers.
// Only those provider entries are kept as an overlay so OpenCode's Console
// models win over the global models.dev snapshot without replacing it.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../utils/app_directories.dart';
import 'catalog_snapshot_epoch.dart';
import 'model_catalog.dart';

/// One HTTP result reduced to what the refresh path needs.
class CatalogHttpResponse {
  const CatalogHttpResponse({
    required this.statusCode,
    this.body = '',
    this.etag,
  });

  final int statusCode;
  final String body;
  final String? etag;
}

typedef CatalogFetcher = Future<CatalogHttpResponse> Function(
  Uri uri,
  Map<String, String> headers,
);

/// One model to warm the catalog for.
class CatalogWarmTarget {
  const CatalogWarmTarget({
    required this.apiModelId,
    this.providerId,
    this.host,
    this.openCode = false,
  });

  /// Upstream model id (resolved `apiModelId` override, OpenCode normalized).
  final String apiModelId;

  /// Provider hints for the OpenCode overlay lookup.
  final String? providerId;
  final String? host;

  /// true = query the OpenCode overlay (`models.opencode.ai`).
  final bool openCode;
}

class ModelCatalogService {
  ModelCatalogService({
    Future<String> Function()? snapshotLoader,
    Future<String> Function()? openCodeSnapshotLoader,
    Future<Directory?> Function()? cacheDirectoryLoader,
    Future<SharedPreferences> Function()? prefsLoader,
    CatalogFetcher? fetcher,
    CatalogFetcher? openCodeFetcher,
    bool? isWeb,
    int? bundledEpochMs,
  }) : _snapshotLoader = snapshotLoader ?? _loadBundledSnapshot,
       _openCodeSnapshotLoader =
           openCodeSnapshotLoader ?? _loadBundledOpenCodeSnapshot,
       _cacheDirectoryLoader = cacheDirectoryLoader ?? _cacheDirectory,
       _prefsLoader = prefsLoader ?? SharedPreferences.getInstance,
       _fetcher = fetcher ?? _defaultFetcher,
       _openCodeFetcher = openCodeFetcher ?? _defaultFetcher,
       _isWeb = isWeb ?? kIsWeb,
       _bundledEpochMs = bundledEpochMs ?? kBundledCatalogEpochMs;

  /// Shared service instance. Tests may substitute a fake; production never
  /// replaces it at runtime.
  static ModelCatalogService instance = ModelCatalogService();

  static const String snapshotAsset = 'assets/model_catalog/models_dev.json';
  static const String openCodeSnapshotAsset =
      'assets/model_catalog/opencode.json';
  static const String cacheFileName = 'model_catalog_v1.json';
  static const String openCodeCacheFileName = 'opencode_catalog_v1.json';
  static const String fetchedAtPrefsKey = 'model_catalog_fetched_at_v1';
  static const String openCodeFetchedAtPrefsKey =
      'opencode_catalog_fetched_at_v1';
  static const String etagPrefsKey = 'model_catalog_etag_v1';
  static const String openCodeEtagPrefsKey = 'opencode_catalog_etag_v1';
  static const String sourceUrl = 'https://models.dev/api.json';
  static const String openCodeSourceUrl = 'https://models.opencode.ai/api.json';
  static const Set<String> openCodeProviderIds = <String>{
    'opencode',
    'opencode-go',
  };
  static const Duration requestTimeout = Duration(seconds: 15);

  final Future<String> Function() _snapshotLoader;
  final Future<String> Function() _openCodeSnapshotLoader;
  final Future<Directory?> Function() _cacheDirectoryLoader;
  final Future<SharedPreferences> Function() _prefsLoader;
  final CatalogFetcher _fetcher;
  final CatalogFetcher _openCodeFetcher;
  final bool _isWeb;
  final int _bundledEpochMs;

  Future<void>? _loadInflight;
  Future<ModelCatalog?>? _refreshInflight;
  Future<ModelCatalog?>? _openCodeRefreshInflight;
  bool _loaded = false;
  String? _baseJson;
  String? _overlayJson;
  bool _baseFromSnapshot = false;
  bool _overlayFromSnapshot = false;

  /// Whether any catalog (cache, snapshot, or a refresh) is loaded.
  bool get isLoaded => _loaded && ModelCatalog.instance != null;

  /// Load the catalog once: memory → cache file → bundled snapshot.
  ///
  /// Safe to call from multiple places; concurrent calls share one load.
  Future<void> ensureLoaded() {
    if (_loaded && ModelCatalog.instance != null) {
      return Future<void>.value();
    }
    return _loadInflight ??= _load().whenComplete(() => _loadInflight = null);
  }

  Future<void> _load() async {
    if (ModelCatalog.instance != null) {
      _loaded = true;
      return;
    }
    SharedPreferences? prefs;
    try {
      prefs = await _prefsLoader();
    } catch (_) {}
    final cachedBase = _isWeb ? null : await _readCacheFile(cacheFileName);
    final cachedOverlay = _isWeb
        ? null
        : await _readCacheFile(openCodeCacheFileName);

    if (cachedBase != null) {
      final fetchedAt = prefs?.getInt(fetchedAtPrefsKey) ?? 0;
      final cacheIsFresh = fetchedAt > 0 && fetchedAt >= _bundledEpochMs;
      if (cacheIsFresh) {
        if (await _tryInstallCachedBase(cachedBase, cachedOverlay, prefs)) {
          return;
        }
        // The base itself cannot parse: drop it and use the snapshot.
        await _deleteCacheFile(cacheFileName);
      } else {
        // A cache older than the bundled snapshot (or with no timestamp) must
        // not hide models shipped by an app update. Try the snapshot first, but
        // keep the cache when no usable snapshot exists.
        final snapshotBase = await _readBundled(_snapshotLoader);
        if (snapshotBase != null &&
            snapshotBase.isNotEmpty &&
            await _tryInstallSnapshotBase(
              snapshotBase,
              cachedOverlay,
              prefs,
              deleteCacheFile: true,
            )) {
          return;
        }
        if (await _tryInstallCachedBase(cachedBase, cachedOverlay, prefs)) {
          return;
        }
        await _deleteCacheFile(cacheFileName);
      }
    }

    // The base is not coming from the cache file (missing, corrupt, Web, or
    // there is no snapshot at all): clear orphaned base prefs so the next
    // refresh cannot get a 304 for an old cache that is gone.
    _baseFromSnapshot = true;
    await _clearBasePrefs(prefs);

    final snapshotBase = await _readBundled(_snapshotLoader);
    if (snapshotBase == null || snapshotBase.isEmpty) {
      // Nothing installed (no cache, no snapshot): neither half came from a
      // cache file, so clear both sets of orphaned prefs.
      _overlayFromSnapshot = true;
      await _clearOpenCodePrefs(prefs);
      _debugLogSource();
      return;
    }
    final preferredOverlay =
        cachedOverlay ?? await _readBundled(_openCodeSnapshotLoader);
    final result = await _installBaseWithOverlayFallback(
      snapshotBase,
      preferredOverlay,
      overlayFromCache: cachedOverlay != null,
    );
    _overlayFromSnapshot = !result.overlayFromCache;
    if (_overlayFromSnapshot) await _clearOpenCodePrefs(prefs);
    if (result.baseInstalled) _loaded = true;
    _debugLogSource();
  }

  Future<bool> _tryInstallCachedBase(
    String cachedBase,
    String? cachedOverlay,
    SharedPreferences? prefs,
  ) async {
    final preferredOverlay =
        cachedOverlay ?? await _readBundled(_openCodeSnapshotLoader);
    final result = await _installBaseWithOverlayFallback(
      cachedBase,
      preferredOverlay,
      overlayFromCache: cachedOverlay != null,
    );
    if (!result.baseInstalled) return false;
    _baseFromSnapshot = false;
    _overlayFromSnapshot = !result.overlayFromCache;
    if (_overlayFromSnapshot) await _clearOpenCodePrefs(prefs);
    _loaded = true;
    _debugLogSource();
    return true;
  }

  Future<bool> _tryInstallSnapshotBase(
    String snapshotBase,
    String? cachedOverlay,
    SharedPreferences? prefs, {
    required bool deleteCacheFile,
  }) async {
    final preferredOverlay =
        cachedOverlay ?? await _readBundled(_openCodeSnapshotLoader);
    final result = await _installBaseWithOverlayFallback(
      snapshotBase,
      preferredOverlay,
      overlayFromCache: cachedOverlay != null,
    );
    if (!result.baseInstalled) return false;
    _baseFromSnapshot = true;
    _overlayFromSnapshot = !result.overlayFromCache;
    if (deleteCacheFile) await _deleteCacheFile(cacheFileName);
    await _clearBasePrefs(prefs);
    if (_overlayFromSnapshot) await _clearOpenCodePrefs(prefs);
    _loaded = true;
    _debugLogSource();
    return true;
  }

  Future<void> _clearBasePrefs(SharedPreferences? prefs) async {
    if (prefs == null) return;
    try {
      await prefs.remove(etagPrefsKey);
      await prefs.remove(fetchedAtPrefsKey);
    } catch (_) {}
  }

  Future<void> _clearOpenCodePrefs(SharedPreferences? prefs) async {
    if (prefs == null) return;
    try {
      await prefs.remove(openCodeEtagPrefsKey);
      await prefs.remove(openCodeFetchedAtPrefsKey);
    } catch (_) {}
  }

  Future<void> _debugLogSource() async {
    if (!kDebugMode) return;
    try {
      final prefs = await _prefsLoader();
      debugPrint(
        '[ModelCatalog] source base=${_baseFromSnapshot ? 'snapshot' : 'cache'} '
        'overlay=${_overlayFromSnapshot ? 'snapshot' : 'cache'} '
        'bundledEpoch=$_bundledEpochMs '
        'fetchedAt=${prefs.getInt(fetchedAtPrefsKey) ?? 0} '
        'etag=${prefs.getString(etagPrefsKey) != null} '
        'openCodeFetchedAt=${prefs.getInt(openCodeFetchedAtPrefsKey) ?? 0} '
        'openCodeEtag=${prefs.getString(openCodeEtagPrefsKey) != null}',
      );
    } catch (_) {}
  }

  /// Installs [baseJson] with [overlayJson], classifying which half failed so
  /// a corrupt overlay never costs the base cache.
  ///
  /// `baseInstalled` is false only when the base itself cannot parse;
  /// `overlayFromCache` reports whether the installed overlay came from the
  /// cache file (false when it came from the bundled snapshot or was absent).
  Future<({bool baseInstalled, bool overlayFromCache})>
  _installBaseWithOverlayFallback(
    String baseJson,
    String? overlayJson, {
    required bool overlayFromCache,
  }) async {
    if (await _installMergedJson(baseJson, overlayJson)) {
      _baseJson = baseJson;
      _overlayJson = overlayJson;
      return (
        baseInstalled: true,
        overlayFromCache: overlayFromCache && overlayJson != null,
      );
    }
    // The overlay may be the corrupt half; install the base alone.
    if (!await _installMergedJson(baseJson, null)) {
      return (baseInstalled: false, overlayFromCache: false);
    }
    _baseJson = baseJson;
    _overlayJson = null;
    if (overlayFromCache) {
      // Drop the bad overlay cache and fall back to the bundled overlay.
      await _deleteCacheFile(openCodeCacheFileName);
      final bundled = await _readBundled(_openCodeSnapshotLoader);
      if (bundled != null && await _installMergedJson(baseJson, bundled)) {
        _overlayJson = bundled;
      }
    }
    // The installed overlay (if any) is the bundled snapshot, never the cache.
    return (baseInstalled: true, overlayFromCache: false);
  }

  Future<String?> _readBundled(Future<String> Function() loader) async {
    try {
      return await loader();
    } catch (_) {
      return null;
    }
  }

  /// Decodes, merges and builds the catalog in a single background isolate.
  ///
  /// The installing parse doubles as validation, so a corrupt cache is
  /// classified by the caller from the return value. Doing the merge on the UI
  /// isolate used to decode the 2.5 MB base and encode it again before another
  /// isolate parsed the result.
  Future<bool> _installMergedJson(String baseJson, String? overlayJson) async {
    try {
      final catalog = await compute(_parseMergedCatalog, <String?>[
        baseJson,
        overlayJson,
      ]);
      if (catalog.providerCount == 0) return false;
      ModelCatalog.instance = catalog;
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _installMerged() async {
    // A base catalog is mandatory. Without it an overlay-only catalog would
    // contain just `opencode`/`opencode-go` and silently degrade every other
    // provider's capability lookup.
    final base = _baseJson;
    if (base == null) return false;
    return _installMergedJson(base, _overlayJson);
  }

  Future<bool> _installBase(String json) async {
    final previous = _baseJson;
    _baseJson = json;
    if (await _installMerged()) return true;
    _baseJson = previous;
    return false;
  }

  Future<bool> _installOverlay(String json) async {
    final previous = _overlayJson;
    _overlayJson = json;
    if (await _installMerged()) return true;
    _overlayJson = previous;
    return false;
  }

  /// Refresh when the last successful fetch is older than [days].
  ///
  /// Returns without a request when fresh or when the fetch fails.
  Future<ModelCatalog?> refreshIfStale({
    int days = 30,
    http.Client? client,
  }) async {
    final fetchedAt = await _readFetchedAt(fetchedAtPrefsKey);
    final age = DateTime.now().millisecondsSinceEpoch - fetchedAt;
    if (fetchedAt > 0 && age < days * 24 * 60 * 60 * 1000) return null;
    return refresh(client: client);
  }

  /// Make sure the catalog knows [apiModelId], fetching once when it does not.
  ///
  /// A catalog hit returns immediately — no request.
  Future<ModelCatalog?> refreshForModel(
    String apiModelId, {
    http.Client? client,
  }) async {
    final catalog = ModelCatalog.instance;
    if (catalog != null && catalog.hasModel(apiModelId)) return null;
    return refresh(client: client);
  }

  /// Refresh the OpenCode overlay when it is older than [days] (default 30).
  Future<ModelCatalog?> refreshOpenCodeIfStale({
    int days = 30,
    http.Client? client,
  }) async {
    final fetchedAt = await _readFetchedAt(openCodeFetchedAtPrefsKey);
    final age = DateTime.now().millisecondsSinceEpoch - fetchedAt;
    if (fetchedAt > 0 && age < days * 24 * 60 * 60 * 1000) return null;
    return refreshOpenCode(client: client);
  }

  /// Refresh the OpenCode overlay when [apiModelId] is unknown for the
  /// provider-specific view. A hit returns immediately.
  Future<ModelCatalog?> refreshOpenCodeForModel(
    String apiModelId, {
    String? providerId,
    String? host,
    http.Client? client,
  }) async {
    final catalog = ModelCatalog.instance;
    if (catalog != null &&
        catalog.lookup(
              providerId: providerId,
              host: host,
              modelId: apiModelId,
            ) !=
            null) {
      return null;
    }
    return refreshOpenCode(client: client);
  }

  /// Warm the catalog for newly added/edited models.
  ///
  /// Targets are deduplicated; base targets run before OpenCode overlay
  /// targets because the overlay cannot install without a base. A hit skips
  /// the request, and the first successful refresh covers the remaining
  /// targets (early-exit). Never throws.
  Future<void> warmForModels(
    Iterable<CatalogWarmTarget> targets, {
    http.Client? client,
  }) async {
    try {
      final deduped = <String, CatalogWarmTarget>{};
      for (final target in targets) {
        final id = target.apiModelId.trim();
        if (id.isEmpty) continue;
        final key = <String>[
          target.openCode ? 'oc' : 'base',
          target.providerId ?? '',
          target.host ?? '',
          id.toLowerCase(),
        ].join('|');
        deduped.putIfAbsent(key, () => target);
      }
      if (deduped.isEmpty) return;

      await ensureLoaded();
      final baseTargets = deduped.values.where((t) => !t.openCode).toList();
      final openCodeTargets = deduped.values.where((t) => t.openCode).toList();

      var attemptedBase = false;
      for (final target in baseTargets) {
        final catalog = ModelCatalog.instance;
        if (catalog != null && catalog.hasModel(target.apiModelId)) continue;
        if (attemptedBase) break;
        attemptedBase = true;
        await refresh(client: client);
      }

      if (openCodeTargets.isEmpty) return;
      if (_baseJson == null) {
        // Overlay install requires a base catalog; fetch it once first. Do
        // not retry when the base loop already attempted a refresh.
        if (attemptedBase) return;
        await refresh(client: client);
        if (_baseJson == null) return;
      }
      var attemptedOverlay = false;
      for (final target in openCodeTargets) {
        final catalog = ModelCatalog.instance;
        if (catalog != null &&
            catalog.lookup(
                  providerId: target.providerId,
                  host: target.host,
                  modelId: target.apiModelId,
                ) !=
                null) {
          continue;
        }
        if (attemptedOverlay) break;
        attemptedOverlay = true;
        await refreshOpenCodeForModel(
          target.apiModelId,
          providerId: target.providerId,
          host: target.host,
          client: client,
        );
      }
    } catch (e) {
      if (kDebugMode) debugPrint('[ModelCatalog] warmForModels failed: $e');
    }
  }

  /// Force one refresh. Concurrent callers share the in-flight request.
  ///
  /// [client] lets a provider-configured proxy carry the request; it is not
  /// closed here (the caller owns it).
  Future<ModelCatalog?> refresh({http.Client? client}) {
    return _refreshInflight ??= _refresh(client)
        .whenComplete(() => _refreshInflight = null);
  }

  /// Force one OpenCode overlay refresh.
  Future<ModelCatalog?> refreshOpenCode({http.Client? client}) {
    return _openCodeRefreshInflight ??= _refreshOpenCode(client)
        .whenComplete(() => _openCodeRefreshInflight = null);
  }

  Future<ModelCatalog?> _refresh(http.Client? client) async {
    final prefs = await _prefsLoader();
    // A snapshot-sourced base has no valid cached ETag; skip the conditional
    // header even if the prefs removal failed or was skipped (Web).
    final etag = _baseFromSnapshot ? null : prefs.getString(etagPrefsKey);
    final headers = <String, String>{'Accept': 'application/json'};
    if (etag != null && etag.trim().isNotEmpty) {
      headers['If-None-Match'] = etag.trim();
    }
    CatalogHttpResponse response;
    try {
      response = await _fetch(
        Uri.parse(sourceUrl),
        headers,
        client,
      ).timeout(requestTimeout);
    } catch (_) {
      return null;
    }

    if (response.statusCode == 304) {
      await prefs.setInt(
        fetchedAtPrefsKey,
        DateTime.now().millisecondsSinceEpoch,
      );
      return null;
    }
    if (response.statusCode < 200 || response.statusCode >= 300) return null;

    String pruned;
    try {
      // Pruning decodes the multi-megabyte upstream payload and re-encodes
      // the reduced map; keep it off the UI isolate just like the install
      // parse (compute runs inline on web, which has no isolates).
      pruned = await compute(pruneCatalogJson, response.body);
    } catch (_) {
      return null;
    }
    final installed = await _installBase(pruned);
    if (!installed) return null;
    _baseFromSnapshot = false;
    _loaded = true;

    final now = DateTime.now().millisecondsSinceEpoch;
    if (!_isWeb) await _writeCacheFile(cacheFileName, pruned);
    await prefs.setInt(fetchedAtPrefsKey, now);
    final newEtag = response.etag;
    if (newEtag != null && newEtag.trim().isNotEmpty) {
      await prefs.setString(etagPrefsKey, newEtag.trim());
    } else if (etag != null) {
      await prefs.remove(etagPrefsKey);
    }
    return ModelCatalog.instance;
  }

  Future<ModelCatalog?> _refreshOpenCode(http.Client? client) async {
    final prefs = await _prefsLoader();
    final etag = _overlayFromSnapshot
        ? null
        : prefs.getString(openCodeEtagPrefsKey);
    final headers = <String, String>{'Accept': 'application/json'};
    if (etag != null && etag.trim().isNotEmpty) {
      headers['If-None-Match'] = etag.trim();
    }
    CatalogHttpResponse response;
    try {
      response = await _fetchOpenCode(
        Uri.parse(openCodeSourceUrl),
        headers,
        client,
      ).timeout(requestTimeout);
    } catch (_) {
      return null;
    }

    if (response.statusCode == 304) {
      await prefs.setInt(
        openCodeFetchedAtPrefsKey,
        DateTime.now().millisecondsSinceEpoch,
      );
      return null;
    }
    if (response.statusCode < 200 || response.statusCode >= 300) return null;

    String overlay;
    try {
      overlay = await compute(_pruneOpenCodeCatalog, response.body);
    } catch (_) {
      return null;
    }
    final dynamic decoded = jsonDecode(overlay);
    if (decoded is! Map || decoded.isEmpty) return null;

    final installed = await _installOverlay(overlay);
    if (!installed) return null;
    _overlayFromSnapshot = false;

    final now = DateTime.now().millisecondsSinceEpoch;
    if (!_isWeb) await _writeCacheFile(openCodeCacheFileName, overlay);
    await prefs.setInt(openCodeFetchedAtPrefsKey, now);
    final newEtag = response.etag;
    if (newEtag != null && newEtag.trim().isNotEmpty) {
      await prefs.setString(openCodeEtagPrefsKey, newEtag.trim());
    } else if (etag != null) {
      await prefs.remove(openCodeEtagPrefsKey);
    }
    return ModelCatalog.instance;
  }

  Future<CatalogHttpResponse> _fetch(
    Uri uri,
    Map<String, String> headers,
    http.Client? client,
  ) {
    return _fetchWith(uri, headers, client, _fetcher);
  }

  Future<CatalogHttpResponse> _fetchOpenCode(
    Uri uri,
    Map<String, String> headers,
    http.Client? client,
  ) {
    return _fetchWith(uri, headers, client, _openCodeFetcher);
  }

  Future<CatalogHttpResponse> _fetchWith(
    Uri uri,
    Map<String, String> headers,
    http.Client? client,
    CatalogFetcher fetcher,
  ) async {
    if (client == null) return fetcher(uri, headers);
    final response = await client.get(uri, headers: headers);
    return CatalogHttpResponse(
      statusCode: response.statusCode,
      body: response.body,
      etag: response.headers['etag'],
    );
  }

  Future<String?> _readCacheFile(String fileName) async {
    try {
      final dir = await _cacheDirectoryLoader();
      if (dir == null) return null;
      final file = File('${dir.path}/$fileName');
      if (!await file.exists()) return null;
      return await file.readAsString();
    } catch (_) {
      return null;
    }
  }

  Future<void> _deleteCacheFile(String fileName) async {
    try {
      final dir = await _cacheDirectoryLoader();
      if (dir == null) return;
      final file = File('${dir.path}/$fileName');
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  Future<void> _writeCacheFile(String fileName, String contents) async {
    try {
      final dir = await _cacheDirectoryLoader();
      if (dir == null) return;
      await dir.create(recursive: true);
      final target = File('${dir.path}/$fileName');
      final temp = File('${dir.path}/$fileName.tmp');
      await temp.writeAsString(contents, flush: true);
      if (await target.exists()) await target.delete();
      await temp.rename(target.path);
    } catch (_) {
      // Cache is an optimization only.
    }
  }

  Future<int> _readFetchedAt(String key) async {
    try {
      final prefs = await _prefsLoader();
      return prefs.getInt(key) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// Test/debug helper: forget the loaded state (does not touch the disk).
  @visibleForTesting
  void debugReset() {
    _loaded = false;
    _baseJson = null;
    _overlayJson = null;
    _baseFromSnapshot = false;
    _overlayFromSnapshot = false;
    _loadInflight = null;
    _refreshInflight = null;
    _openCodeRefreshInflight = null;
    ModelCatalog.debugReset();
  }

  static Future<String> _loadBundledSnapshot() =>
      _loadBundledAsset(snapshotAsset);

  static Future<String> _loadBundledOpenCodeSnapshot() =>
      _loadBundledAsset(openCodeSnapshotAsset);

  static Future<String> _loadBundledAsset(String asset) async {
    final data = await rootBundle.load(asset);
    return utf8.decode(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      allowMalformed: true,
    );
  }

  static Future<Directory?> _cacheDirectory() async {
    try {
      return await AppDirectories.getCacheDirectory();
    } catch (_) {
      return null;
    }
  }

  static Future<CatalogHttpResponse> _defaultFetcher(
    Uri uri,
    Map<String, String> headers,
  ) async {
    final client = http.Client();
    try {
      final response = await client.get(uri, headers: headers);
      return CatalogHttpResponse(
        statusCode: response.statusCode,
        body: response.body,
        etag: response.headers['etag'],
      );
    } finally {
      client.close();
    }
  }
}

/// Single-pass cold load: decode base + optional overlay, merge, build.
///
/// A non-null overlay that is valid JSON but not a provider map is treated as
/// corrupt (throws), so the caller drops that cache and falls back to the
/// bundled overlay instead of silently keeping a useless file.
ModelCatalog _parseMergedCatalog(List<String?> pair) {
  final base = jsonDecodeCatalog(pair[0]!);
  final rawOverlay = pair.length > 1 ? pair[1] : null;
  if (rawOverlay == null) return ModelCatalog.fromJson(base);
  final decodedOverlay = jsonDecode(rawOverlay);
  if (decodedOverlay is! Map) {
    throw const FormatException('catalog overlay is not a JSON object');
  }
  return ModelCatalog.fromJson(
    mergeCatalogMaps(base, decodedOverlay.cast<String, dynamic>()),
  );
}

String _pruneOpenCodeCatalog(String rawJson) =>
    _extractOpenCodeProviders(pruneCatalogJson(rawJson));

String _extractOpenCodeProviders(String prunedJson) =>
    ensureCatalogProviderAlias(
      filterCatalogProviders(
        prunedJson,
        ModelCatalogService.openCodeProviderIds,
      ),
      alias: 'opencode',
      source: 'opencode-go',
    );
