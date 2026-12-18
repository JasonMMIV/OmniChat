// Validation + atomic persistence for generated / image-to-image results.
//
// Files land in the existing `<appData>/images` directory so the chat preview,
// backup, storage usage and sharing flows keep working unchanged. The exact
// path is granted separately through `ToolImageAccessLedger` — the directory
// itself is never added to any tool-image allow root.

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../../utils/app_directories.dart';
import '../api/image_generation_result.dart';

class GeneratedImageStoreException implements Exception {
  const GeneratedImageStoreException(this.code, [this.detail = '']);

  final String code;
  final String detail;

  @override
  String toString() => detail.isEmpty
      ? 'GeneratedImageStoreException($code)'
      : 'GeneratedImageStoreException($code): $detail';
}

/// One persisted image plus the facts the tool result reports.
class SavedGeneratedImage {
  const SavedGeneratedImage({
    required this.path,
    required this.mime,
    required this.width,
    required this.height,
    required this.sha256,
  });

  final String path;
  final String mime;
  final int width;
  final int height;
  final String sha256;
}

class GeneratedImageStore {
  GeneratedImageStore._();

  /// Source-image caps (`ImageToolSourcePolicy`): a reference image that may
  /// be inlined into an edit request.
  static const int maxBytes = 20 * 1024 * 1024;
  static const int maxDimension = 8192;
  static const int maxPixels = 40 * 1000 * 1000;

  /// Output-image caps: Gemini Nano Banana 3 can return 8192×8192 (67.1 MP),
  /// so the output budget is wider than the source budget. The chat path and
  /// `generate_image` both enforce these.
  static const int maxOutputBytes = 48 * 1024 * 1024;
  static const int maxOutputDimension = 8192;
  static const int maxOutputPixels = 72 * 1000 * 1000;

  /// Validates [bytes] and writes them to `<appData>/images`.
  ///
  /// [usedEdits] selects the `edit_` filename prefix (the call went through
  /// `/images/edits` or the Agnes `extra_body.image` path). The prefix is
  /// internal: the UI still calls the tool "Generate image".
  static Future<SavedGeneratedImage> save(
    Uint8List bytes, {
    required String mime,
    required bool usedEdits,
    String? directory,
  }) async {
    if (bytes.isEmpty) {
      throw const GeneratedImageStoreException('image_decode_failed');
    }
    if (bytes.length > maxOutputBytes) {
      throw const GeneratedImageStoreException('image_too_large');
    }
    // Magic bytes are authoritative: the declared MIME is kept only for API
    // compatibility and must never promote an unsupported payload (e.g. BMP
    // bytes declared as image/png) into a persisted PNG/JPEG/WebP file.
    final detected = detectImageMime(bytes);
    if (detected == null) {
      throw const GeneratedImageStoreException('image_decode_failed');
    }
    // Header-only size read: an 8K decode would allocate hundreds of MB on the
    // UI isolate, and persisting does not need the pixels.
    final dimensions = outputDimensionsOf(bytes);
    if (dimensions == null) {
      throw const GeneratedImageStoreException('image_decode_failed');
    }
    if (!withinOutputLimits(bytes.length, dimensions.$1, dimensions.$2)) {
      throw const GeneratedImageStoreException('image_too_large');
    }
    final ext = imageExtensionForMime(detected);
    final sha = sha256.convert(bytes).toString();

    final dir = directory == null
        ? await AppDirectories.getImagesDirectory()
        : Directory(directory);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    const uuid = Uuid();
    final prefix = usedEdits ? 'edit_' : 'gen_';
    for (var attempt = 0; attempt < 5; attempt++) {
      final micros = DateTime.now().microsecondsSinceEpoch;
      final id = uuid.v4().replaceAll('-', '').substring(0, 8);
      final target = File(p.join(dir.path, '$prefix${micros}_$id.$ext'));
      if (await target.exists()) continue;
      final tmp = File('${target.path}.tmp');
      try {
        await tmp.writeAsBytes(bytes, flush: true);
        await tmp.rename(target.path);
      } on FileSystemException catch (e) {
        try {
          if (await tmp.exists()) await tmp.delete();
        } catch (_) {}
        if (attempt == 4) {
          throw GeneratedImageStoreException('image_write_failed', e.message);
        }
        continue;
      }
      return SavedGeneratedImage(
        path: target.path,
        mime: detected,
        width: dimensions.$1,
        height: dimensions.$2,
        sha256: sha,
      );
    }
    throw const GeneratedImageStoreException('image_write_failed');
  }

  /// Header-only size read (no pixel decode). Returns null when the header is
  /// not a supported image.
  static (int, int)? _dimensions(Uint8List bytes) {
    if (bytes.isEmpty) return null;
    try {
      final decoder = img.findDecoderForData(bytes);
      if (decoder == null) return null;
      final info = decoder.startDecode(bytes);
      if (info == null || info.width <= 0 || info.height <= 0) return null;
      return (info.width, info.height);
    } catch (_) {
      return null;
    }
  }

  /// Reads the intrinsic size of an already-verified image file. Returns null
  /// when the header cannot be decoded.
  static (int, int)? dimensionsOf(Uint8List bytes) => _dimensions(bytes);

  /// Output counterpart of [dimensionsOf] (same header read, different caps are
  /// applied by the caller).
  static (int, int)? outputDimensionsOf(Uint8List bytes) => _dimensions(bytes);

  /// True when [width] × [height] is inside the source-image caps.
  static bool withinLimits(int byteLength, int width, int height) {
    if (byteLength <= 0 || byteLength > maxBytes) return false;
    if (width <= 0 || height <= 0) return false;
    if (width > maxDimension || height > maxDimension) return false;
    return width * height <= math.max(1, maxPixels);
  }

  /// True when [width] × [height] and the byte budget fit the output caps.
  static bool withinOutputLimits(int byteLength, int width, int height) {
    if (byteLength <= 0 || byteLength > maxOutputBytes) return false;
    if (width <= 0 || height <= 0) return false;
    if (width > maxOutputDimension || height > maxOutputDimension) {
      return false;
    }
    return width * height <= math.max(1, maxOutputPixels);
  }
}
