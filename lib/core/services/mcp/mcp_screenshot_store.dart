import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../../../utils/app_directories.dart';
import '../api/vision_image_codec.dart';
import 'mcp_image_limits.dart';

/// P3-1 browser QA: persists base64 image content returned by MCP tools
/// (e.g. Playwright `browser_take_screenshot`) under the app-private cache
/// directory so the tool card can render what the model saw.
///
/// Zero-residue ruling (plan §0.2): nothing is written into the user's
/// workspace — screenshots live in `<cache>/mcp_screenshots/` and are pruned
/// to the newest [maxKept] files / [maxTotalBytes] on every write.
///
/// Hardening (plan: OmniChat 圖片正規化管線優化計畫.md §E):
/// * the base64 length is checked BEFORE `base64.decode`, so an oversized
///   payload never allocates its full decoded bytes;
/// * writes go to a sibling `.tmp` file and are renamed into place, so an
///   interrupted write never leaves a half-written final screenshot;
/// * pruning also enforces a total byte budget and skips `.tmp` files that a
///   concurrent [save] may still be writing (stale `.tmp` older than
///   [_tmpGrace] are cleaned up).
abstract final class McpScreenshotStore {
  McpScreenshotStore._();

  /// How many screenshots to keep before pruning the oldest.
  static const int maxKept = 40;

  /// Total size budget for persisted screenshots (across all kept files).
  static const int maxTotalBytes = 128 * 1024 * 1024;

  /// `.tmp` files younger than this are considered in-flight and never pruned.
  static const Duration _tmpGrace = Duration(minutes: 5);

  /// Per-directory prune chains: concurrent saves in the same directory must
  /// not race the same listing, while different `into` directories (tests)
  /// stay independent.
  static final Map<String, Future<void>> _pruneChains =
      <String, Future<void>>{};

  /// The app-private cache directory that holds MCP screenshots. Exposed so
  /// the Stage 2 tool-image planner can allow-list exactly this root.
  static Future<Directory> directory() async {
    return Directory(
      '${(await AppDirectories.getCacheDirectory()).path}/mcp_screenshots',
    );
  }

  static String _extensionFor(String mimeType) {
    switch (mimeType) {
      case 'image/jpeg':
      case 'image/jpg':
        return 'jpg';
      case 'image/webp':
        return 'webp';
      case 'image/gif':
        return 'gif';
      default:
        return 'png';
    }
  }

  /// Decodes [base64Data] and writes it into [into] (defaults to the app
  /// cache's `mcp_screenshots` folder). Returns the absolute file path, or
  /// null when the payload is empty / too large / not decodable, or the write
  /// fails — screenshots are best-effort and must never break the tool result.
  static Future<String?> save({
    required String mimeType,
    required String base64Data,
    Directory? into,
  }) async {
    final trimmed = base64Data.trim();
    if (trimmed.isEmpty) return null;

    // Size gate first: decoding a multi-hundred-MB base64 string just to
    // discover it is over the limit is an avoidable memory spike. The shared
    // 12 MB ceiling is the same one the tool-image codec uses.
    final approx = approxBase64Bytes(trimmed);
    if (approx <= 0 || approx > VisionImageCodec.defaultMaxRawBytes) {
      return null;
    }

    final Uint8List bytes;
    try {
      bytes = base64.decode(trimmed);
    } catch (_) {
      return null;
    }
    if (bytes.isEmpty) return null;

    File? temp;
    try {
      final dir = into ?? await directory();
      await dir.create(recursive: true);
      final name =
          'mcp_shot_${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(1 << 32)}.${_extensionFor(mimeType)}';
      final target = File('${dir.path}/$name');
      temp = File('${target.path}.tmp');
      await temp.writeAsBytes(bytes, flush: true);
      await temp.rename(target.path);
      temp = null;
      unawaited(prune(into: dir));
      return target.path;
    } catch (_) {
      if (temp != null) {
        try {
          if (await temp.exists()) await temp.delete();
        } catch (_) {}
      }
      return null;
    }
  }

  /// Prunes [keep] / [maxTotalBytesLimit] (best-effort) and returns a future
  /// that completes when this directory's queued prune has finished. Calls for
  /// the same directory are serialized; different directories are independent.
  static Future<void> prune({
    int keep = maxKept,
    int maxTotalBytesLimit = maxTotalBytes,
    Directory? into,
  }) async {
    final safelyKeep = keep < 0 ? 0 : keep;
    final safelyMax = maxTotalBytesLimit < 0 ? 0 : maxTotalBytesLimit;
    final dir = into ?? await directory();
    final key = dir.absolute.path;
    final previous = _pruneChains[key] ?? Future<void>.value();
    late final Future<void> next;
    next = previous
        .catchError((_) {})
        .then(
          (_) => _pruneDirectory(
            dir,
            keep: safelyKeep,
            maxTotalBytesLimit: safelyMax,
          ),
        );
    _pruneChains[key] = next;
    try {
      await next;
    } finally {
      if (identical(_pruneChains[key], next)) {
        _pruneChains.remove(key);
      }
    }
  }

  /// Deletes the oldest screenshots until both caps are satisfied.
  ///
  /// Missing directories and individual stat/delete failures are ignored
  /// (including files a concurrent prune already deleted between listing and
  /// stat). `.tmp` files are excluded from the caps; only stale ones are
  /// removed.
  static Future<void> _pruneDirectory(
    Directory dir, {
    required int keep,
    required int maxTotalBytesLimit,
  }) async {
    try {
      if (!await dir.exists()) return;
      final now = DateTime.now();
      final finals = <(File, DateTime, int)>[];
      // Async listing/stat: prune can run from a UI-isolate `unawaited` call,
      // so it must not block on directory I/O.
      await for (final entry in dir.list(followLinks: false)) {
        if (entry is! File) continue;
        final DateTime modified;
        final int size;
        try {
          modified = await entry.lastModified();
          size = await entry.length();
        } catch (_) {
          continue;
        }
        if (entry.path.endsWith('.tmp')) {
          // Never delete a .tmp that a concurrent save may still be writing.
          if (now.difference(modified) > _tmpGrace) {
            try {
              await entry.delete();
            } catch (_) {}
          }
          continue;
        }
        finals.add((entry, modified, size));
      }
      if (finals.isEmpty) return;

      finals.sort((a, b) => b.$2.compareTo(a.$2)); // newest first
      var remaining = finals.length;
      var total = finals.fold<int>(0, (sum, e) => sum + e.$3);
      for (var i = finals.length - 1; i >= 0; i--) {
        if (remaining <= keep && total <= maxTotalBytesLimit) break;
        final (file, _, size) = finals[i];
        try {
          await file.delete();
          remaining--;
          total -= size;
        } catch (_) {}
      }
    } catch (_) {}
  }
}
