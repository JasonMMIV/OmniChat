import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../utils/app_directories.dart';

/// A decoded pricing cache file.
class PricingCacheEntry {
  const PricingCacheEntry({
    required this.schemaVersion,
    required this.sourceUrl,
    required this.fetchedAt,
    required this.data,
    this.etag,
  });

  final int schemaVersion;
  final String sourceUrl;
  final DateTime fetchedAt;
  final Map<String, dynamic> data;
  final String? etag;
}

/// File-backed cache for public pricing catalogs (TokenRouter, OpenRouter).
///
/// Deliberately separate from [model_list_metadata_cache.dart]: pricing is a
/// cross-provider public catalog with its own TTL/schema/clear lifecycle.
/// Writes use `<file>.tmp` → rename atomic replacement and reads ignore stale
/// `.tmp` files or schema mismatches.
class PricingCacheStore {
  PricingCacheStore({
    required this.fileName,
    this.schemaVersion = 1,
    Future<Directory?> Function()? cacheDirectoryLoader,
  }) : _cacheDirectoryLoader = cacheDirectoryLoader ?? _defaultCacheDirectory;

  final String fileName;
  final int schemaVersion;
  final Future<Directory?> Function() _cacheDirectoryLoader;

  static final List<void Function()> _memoryClearHooks = <void Function()>[];

  static void registerMemoryClearHook(void Function() hook) {
    if (!_memoryClearHooks.contains(hook)) _memoryClearHooks.add(hook);
  }

  /// Invalidate in-memory pricing maps (called after cache directory clears).
  static void clearMemory() {
    for (final hook in List<void Function()>.of(_memoryClearHooks)) {
      try {
        hook();
      } catch (_) {}
    }
  }

  Future<Directory?> _pricingDir() async {
    try {
      final base = await _cacheDirectoryLoader();
      if (base == null) return null;
      return Directory(p.join(base.path, 'pricing'));
    } catch (_) {
      return null;
    }
  }

  Future<PricingCacheEntry?> read() async {
    try {
      final dir = await _pricingDir();
      if (dir == null) return null;
      final file = File(p.join(dir.path, fileName));
      if (!await file.exists()) return null;
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final map = decoded.cast<String, dynamic>();
      final version = map['schemaVersion'];
      if (version is! int || version != schemaVersion) return null;
      final fetchedAtRaw = map['fetchedAt']?.toString() ?? '';
      final fetchedAt = DateTime.tryParse(fetchedAtRaw);
      if (fetchedAt == null) return null;
      final dataRaw = map['data'];
      if (dataRaw is! Map) return null;
      return PricingCacheEntry(
        schemaVersion: version,
        sourceUrl: map['sourceUrl']?.toString() ?? '',
        fetchedAt: fetchedAt.toUtc(),
        data: dataRaw.cast<String, dynamic>(),
        etag: map['etag']?.toString(),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> write({
    required String sourceUrl,
    required DateTime fetchedAt,
    required Map<String, dynamic> data,
    String? etag,
  }) async {
    try {
      final dir = await _pricingDir();
      if (dir == null) return;
      await dir.create(recursive: true);
      final target = File(p.join(dir.path, fileName));
      final temp = File(p.join(dir.path, '$fileName.tmp'));
      final payload = jsonEncode(<String, dynamic>{
        'schemaVersion': schemaVersion,
        'sourceUrl': sourceUrl,
        'fetchedAt': fetchedAt.toUtc().toIso8601String(),
        if (etag != null && etag.trim().isNotEmpty) 'etag': etag.trim(),
        'data': data,
      });
      await temp.writeAsString(payload, flush: true);
      if (await target.exists()) await target.delete();
      await temp.rename(target.path);
    } catch (_) {
      // Cache is an optimization only.
    }
  }

  Future<void> delete() async {
    try {
      final dir = await _pricingDir();
      if (dir == null) return;
      final target = File(p.join(dir.path, fileName));
      if (await target.exists()) await target.delete();
      final temp = File(p.join(dir.path, '$fileName.tmp'));
      if (await temp.exists()) await temp.delete();
    } catch (_) {}
  }

  /// Path of the pricing cache directory (used by tests / storage usage).
  Future<String?> directoryPath() async {
    final dir = await _pricingDir();
    return dir?.path;
  }

  static Future<Directory?> _defaultCacheDirectory() async {
    try {
      return await AppDirectories.getCacheDirectory();
    } catch (_) {
      return null;
    }
  }
}
