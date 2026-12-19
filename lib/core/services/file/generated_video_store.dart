// Persistence helpers for generated video results (`<appData>/videos`).
//
// Mirrors `GeneratedImageStore` (atomic `.part` -> rename, header-only image
// checks, poster sidecar) but for MP4 videos. Never writes the database and
// never touches the tool image ledger.

import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../../utils/app_directories.dart';
import '../api/image_generation_result.dart';
import '../video/video_model_capabilities.dart';

class GeneratedVideoStoreException implements Exception {
  const GeneratedVideoStoreException(this.code, [this.detail = '']);

  final String code;
  final String detail;

  @override
  String toString() => detail.isEmpty
      ? 'GeneratedVideoStoreException($code)'
      : 'GeneratedVideoStoreException($code): $detail';
}

class GeneratedVideoStore {
  GeneratedVideoStore({String? directory}) : _directory = directory;

  final String? _directory;

  static const int maxBytes = 512 * 1024 * 1024;
  static const int maxPosterBytes = 10 * 1024 * 1024;

  Future<Directory> _videosDirectory() async {
    final directory = _directory;
    final dir = directory == null
        ? await AppDirectories.getVideosDirectory()
        : Directory(directory);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Allocates a unique target path `vid_<micros>_<uuid8>.mp4`.
  Future<String> allocateVideoPath() async {
    final dir = await _videosDirectory();
    const uuid = Uuid();
    for (var attempt = 0; attempt < 5; attempt++) {
      final micros = DateTime.now().microsecondsSinceEpoch;
      final id = uuid.v4().replaceAll('-', '').substring(0, 8);
      final target = File(p.join(dir.path, 'vid_${micros}_$id.mp4'));
      if (await target.exists()) continue;
      return target.path;
    }
    throw const GeneratedVideoStoreException('video_write_failed');
  }

  /// Poster sidecar path for a video: `<base>.poster.jpg`.
  static String posterPathFor(String videoPath) {
    final lower = videoPath.toLowerCase();
    final base = lower.endsWith('.mp4')
        ? videoPath.substring(0, videoPath.length - 4)
        : videoPath;
    return '$base.poster.jpg';
  }

  /// Verifies a completed filesystem video file exists and is non-empty
  /// (restore path deliberately does not re-hash up to 512 MiB).
  static Future<bool> completedFileExists(String? path) async {
    if (path == null || path.trim().isEmpty) return false;
    try {
      final file = File(path);
      if (!await file.exists()) return false;
      return await file.length() > 0;
    } catch (_) {
      return false;
    }
  }

  /// Validates and saves poster bytes (provider poster or first-frame
  /// fallback) as `<videoBase>.poster.jpg` (JPEG q85). Returns null on any
  /// failure so the main video result is never failed by a poster problem.
  static Future<String?> savePosterBytes(
    String videoPath,
    Uint8List bytes,
  ) async {
    if (bytes.isEmpty || bytes.length > maxPosterBytes) return null;
    if (detectImageMime(bytes) == null) return null;
    try {
      final normalized = await Isolate.run(() => normalizePosterJpeg(bytes));
      if (normalized == null) return null;
      final target = File(posterPathFor(videoPath));
      final tmp = File('${target.path}.tmp');
      try {
        await tmp.writeAsBytes(normalized, flush: true);
        if (await target.exists()) await target.delete();
        await tmp.rename(target.path);
      } catch (_) {
        try {
          if (await tmp.exists()) await tmp.delete();
        } catch (_) {}
        return null;
      }
      return target.path;
    } catch (_) {
      return null;
    }
  }

  /// First-frame fallback: reads [sourcePath], normalizes it into the video's
  /// poster sidecar. Returns null when missing or undecodable.
  static Future<String?> saveFirstFramePoster(
    String videoPath,
    String? sourcePath,
  ) async {
    if (sourcePath == null || sourcePath.trim().isEmpty) return null;
    try {
      final file = File(sourcePath);
      if (!await file.exists()) return null;
      final length = await file.length();
      if (length <= 0 || length > maxPosterBytes) return null;
      final bytes = await file.readAsBytes();
      return await savePosterBytes(videoPath, bytes);
    } catch (_) {
      return null;
    }
  }

  /// Best-effort delete of a video and its poster sidecar.
  static Future<void> deleteFiles(Iterable<String?> paths) async {
    // Each path may be a video (delete poster sidecar too) or a poster.
    final seen = <String>{};
    for (final raw in paths) {
      if (raw == null || raw.trim().isEmpty) continue;
      final path = raw.trim();
      if (!seen.add(path)) continue;
      await _deleteOne(path);
      final poster = posterPathFor(path);
      if (seen.add(poster)) await _deleteOne(poster);
    }
  }

  static Future<void> _deleteOne(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  /// Returns the number of orphan files removed. Referenced paths are exact
  /// absolute paths of videos/posters from persisted parts. Only files whose
  /// basename starts with `vid_` (or `*.part`) inside the videos directory are
  /// considered.
  Future<int> sweepOrphans(Set<String> referencedPaths) async {
    final directory = _directory;
    final dir = directory == null
        ? await AppDirectories.getVideosDirectory()
        : Directory(directory);
    if (!await dir.exists()) return 0;
    final refs = <String>{for (final path in referencedPaths) _normalize(path)};
    var removed = 0;
    try {
      await for (final ent in dir.list(followLinks: false)) {
        if (ent is! File) continue;
        final name = p.basename(ent.path);
        if (!name.startsWith('vid_')) continue;
        if (name.endsWith('.part')) {
          await _deleteOne(ent.path);
          removed += 1;
          continue;
        }
        if (name.endsWith('.tmp')) {
          await _deleteOne(ent.path);
          removed += 1;
          continue;
        }
        final normalized = _normalize(ent.path);
        if (refs.contains(normalized)) continue;
        if (name.endsWith('.poster.jpg')) {
          final videoPath = _normalize(
            ent.path.substring(0, ent.path.length - '.poster.jpg'.length) +
                '.mp4',
          );
          if (refs.contains(videoPath)) continue;
        } else if (!name.endsWith('.mp4')) {
          continue;
        }
        await _deleteOne(ent.path);
        removed += 1;
      }
    } catch (_) {}
    return removed;
  }

  static String _normalize(String path) {
    final normalized = p.normalize(File(path).absolute.path);
    return Platform.isWindows ? normalized.toLowerCase() : normalized;
  }

  /// Convenience for tests/other writers: validates MP4 magic and writes
  /// [bytes] atomically to a fresh `vid_*` target.
  Future<SavedGeneratedVideo> saveVideoBytes(Uint8List bytes) async {
    if (bytes.isEmpty) {
      throw const GeneratedVideoStoreException('video_unsupported_format');
    }
    if (bytes.length > maxBytes) {
      throw const GeneratedVideoStoreException('video_too_large');
    }
    if (!isMp4Bytes(bytes)) {
      throw const GeneratedVideoStoreException('video_unsupported_format');
    }
    final target = await allocateVideoPath();
    final tmp = File('$target.part');
    try {
      await tmp.writeAsBytes(bytes, flush: true);
      await tmp.rename(target);
    } on FileSystemException catch (e) {
      try {
        if (await tmp.exists()) await tmp.delete();
      } catch (_) {}
      throw GeneratedVideoStoreException('video_write_failed', e.message);
    }
    return SavedGeneratedVideo(
      path: target,
      mime: 'video/mp4',
      bytes: bytes.length,
      sha256: sha256.convert(bytes).toString(),
    );
  }
}

class SavedGeneratedVideo {
  const SavedGeneratedVideo({
    required this.path,
    required this.mime,
    required this.bytes,
    required this.sha256,
  });

  final String path;
  final String mime;
  final int bytes;
  final String sha256;
}

/// MP4 family check: bytes 4..8 == `ftyp`.
bool isMp4Bytes(Uint8List bytes) =>
    bytes.length >= 8 &&
    bytes[4] == 0x66 &&
    bytes[5] == 0x74 &&
    bytes[6] == 0x79 &&
    bytes[7] == 0x70;

/// Decodes and re-encodes a poster as JPEG quality 85. Top-level so it can run
/// inside an isolate. Returns null when decoding fails.
Uint8List? normalizePosterJpeg(Uint8List bytes) {
  try {
    final decoded = img.decodeImage(bytes);
    if (decoded == null || decoded.width <= 0 || decoded.height <= 0) {
      return null;
    }
    return Uint8List.fromList(img.encodeJpg(decoded, quality: 85));
  } catch (_) {
    return null;
  }
}

/// Builds a `VideoGenerationResult` from download facts.
VideoGenerationResult buildVideoResult({
  required String path,
  required int bytes,
  required String sha256,
  String? posterPath,
  String? durationSec,
  String? resolution,
  String? ratio,
}) {
  final duration = int.tryParse((durationSec ?? '').trim());
  return VideoGenerationResult(
    path: path,
    posterPath: posterPath,
    mime: 'video/mp4',
    durationSec: duration,
    resolution: (resolution ?? '').trim().isEmpty ? null : resolution!.trim(),
    ratio: (ratio ?? '').trim().isEmpty ? null : ratio!.trim(),
    bytes: bytes,
    sha256: sha256,
  );
}
