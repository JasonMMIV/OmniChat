// Shared vision image codec for every local image sent to a chat model as
// vision input (tool results, user attachments, `[image:path]` markers,
// local Markdown images, OCR). Pure Dart (dart:io + package:image) so it can
// be unit-tested without Flutter bindings.
//
// Design notes (plan: OmniChat 圖片正規化管線統一實作計畫.md):
//   - Conditional smart pass-through: compact JPEG/PNG/WebP that already fit
//     the target's long-edge limit are forwarded without recompression after a
//     lossless metadata strip (JPEG whitelist marker scan / PNG chunk filter).
//     WebP with EXIF/XMP chunks is re-encoded instead of hand-editing VP8X.
//   - Budgets are enforced on the base64-encoded length
//     (`((bytes + 2) ~/ 3) * 4`), matching the wire payload size.
//   - Decoding is guarded by a header-only check (`startDecode`) before any
//     pixel decode (64 MP / 16384 px hard limits) and always decodes frame 0
//     only, so compressed bombs and animations cannot exhaust memory.
//   - Deterministic encoder: same input + same spec produce the same bytes to
//     keep prompt-cache prefixes stable.

import 'dart:collection';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

/// Wire target that will carry the image.
enum VisionImageTarget { claude, responses, gemini, openAiChat }

/// Usage profile that selects the normalization spec.
enum VisionImageProfile { tool, user, ocr }

/// Base64 length (including `=` padding) of [rawBytes] bytes.
int base64EncodedLength(int rawBytes) => ((rawBytes + 2) ~/ 3) * 4;

/// Whether [modelId] is a Claude model whose vision input accepts the 2576 px
/// high-resolution tier (Claude 4.7+ / 5.x and later).
bool isClaudeHighResVisionModel(String modelId) {
  final lower = modelId.trim().toLowerCase();
  if (lower.isEmpty) return false;
  return RegExp(
    r'(?:^|[/:-])claude(?:-[a-z]+)*-(?:4[._-]7|4[._-][89]|5(?:[._-]|$))',
  ).hasMatch(lower);
}

// Budget constants (MB = MiB, KB = KiB, matching native_input_parts.dart).
const int _mb = 1024 * 1024;
const int _kb = 1024;
const int _maxBase64Standard = 5033164; // 4.8 MiB base64
const int _maxBase64OpenAi = 3670016; // 3.5 MiB base64
const int _totalStandard = 18874368; // 18 MiB base64
const int _totalOpenAi = 12582912; // 12 MiB base64
const int _toolRaw = 12 * _mb;
const int _userRaw = 20 * _mb;
const int _passJpegWebp = 1572864; // 1.5 MiB
const int _passJpegWebpOpenAi = 1258291; // 1.2 MiB
const int _passPng = 150 * _kb;
const int _ocrPassJpegWebp = 3145728; // 3.0 MiB
const int _ocrPassPng = 2621440; // 2.5 MiB

/// Normalization spec resolved from target x profile x model tier.
class VisionImageSpec {
  VisionImageSpec({
    required this.target,
    required this.profile,
    required this.maxLongestEdge,
    required this.maxRawBytes,
    required this.maxBase64Bytes,
    required this.maxTotalBase64Bytes,
    required this.maxImagesPerRequest,
    required this.passThroughJpegWebpBytes,
    required this.passThroughPngBytes,
    required this.jpegQualities,
    required this.minDownscaleEdge,
    required this.allowedPassThroughMimes,
  }) : cacheTag = _buildCacheTag(
         target: target,
         profile: profile,
         maxLongestEdge: maxLongestEdge,
         maxBase64Bytes: maxBase64Bytes,
         maxTotalBase64Bytes: maxTotalBase64Bytes,
         maxImagesPerRequest: maxImagesPerRequest,
         passThroughJpegWebpBytes: passThroughJpegWebpBytes,
         passThroughPngBytes: passThroughPngBytes,
         jpegQualities: jpegQualities,
         minDownscaleEdge: minDownscaleEdge,
         allowedPassThroughMimes: allowedPassThroughMimes,
       );

  final VisionImageTarget target;
  final VisionImageProfile profile;
  final int maxLongestEdge;
  final int maxRawBytes;
  final int maxBase64Bytes;
  final int maxTotalBase64Bytes;
  final int maxImagesPerRequest;
  final int passThroughJpegWebpBytes;
  final int passThroughPngBytes;
  final List<int> jpegQualities;
  final int minDownscaleEdge;
  final Set<String> allowedPassThroughMimes;
  final String cacheTag;

  static VisionImageSpec resolve({
    required VisionImageTarget target,
    required VisionImageProfile profile,
    String? modelId,
  }) {
    final openAi = target == VisionImageTarget.openAiChat;
    final maxBase64 = openAi ? _maxBase64OpenAi : _maxBase64Standard;
    final maxTotal = openAi ? _totalOpenAi : _totalStandard;
    final highRes =
        profile != VisionImageProfile.tool &&
        target == VisionImageTarget.claude &&
        isClaudeHighResVisionModel(modelId ?? '');
    final allowed = <String>{
      'image/jpeg',
      'image/png',
      'image/webp',
      if (target == VisionImageTarget.gemini) ...{'image/heic', 'image/heif'},
    };

    switch (profile) {
      case VisionImageProfile.tool:
        return VisionImageSpec(
          target: target,
          profile: profile,
          maxLongestEdge: target == VisionImageTarget.claude ? 1568 : 2048,
          maxRawBytes: _toolRaw,
          maxBase64Bytes: maxBase64,
          maxTotalBase64Bytes: maxTotal,
          maxImagesPerRequest: openAi ? 4 : 8,
          passThroughJpegWebpBytes: openAi
              ? _passJpegWebpOpenAi
              : _passJpegWebp,
          passThroughPngBytes: _passPng,
          jpegQualities: openAi
              ? const <int>[88, 78, 68, 58]
              : const <int>[90, 80, 70, 60],
          minDownscaleEdge: 768,
          allowedPassThroughMimes: allowed,
        );
      case VisionImageProfile.user:
        final int edge;
        if (target == VisionImageTarget.claude) {
          edge = highRes ? 2576 : 1568;
        } else {
          edge = 2048;
        }
        final List<int> qualities;
        if (target == VisionImageTarget.claude) {
          qualities = const <int>[90, 82, 72, 62];
        } else if (openAi) {
          qualities = const <int>[88, 78, 68, 58];
        } else {
          qualities = const <int>[90, 80, 70, 60];
        }
        return VisionImageSpec(
          target: target,
          profile: profile,
          maxLongestEdge: edge,
          maxRawBytes: _userRaw,
          maxBase64Bytes: maxBase64,
          maxTotalBase64Bytes: maxTotal,
          maxImagesPerRequest: openAi ? 8 : 16,
          passThroughJpegWebpBytes: openAi
              ? _passJpegWebpOpenAi
              : _passJpegWebp,
          passThroughPngBytes: _passPng,
          jpegQualities: qualities,
          minDownscaleEdge: 768,
          allowedPassThroughMimes: allowed,
        );
      case VisionImageProfile.ocr:
        final int edge;
        if (target == VisionImageTarget.claude) {
          edge = highRes ? 2576 : 1568;
        } else {
          edge = 2576;
        }
        return VisionImageSpec(
          target: target,
          profile: profile,
          maxLongestEdge: edge,
          maxRawBytes: _userRaw,
          maxBase64Bytes: maxBase64,
          maxTotalBase64Bytes: maxTotal,
          maxImagesPerRequest: openAi ? 8 : 16,
          passThroughJpegWebpBytes: _ocrPassJpegWebp,
          passThroughPngBytes: _ocrPassPng,
          jpegQualities: const <int>[92, 85, 76],
          minDownscaleEdge: 1024,
          allowedPassThroughMimes: allowed,
        );
    }
  }

  static String _buildCacheTag({
    required VisionImageTarget target,
    required VisionImageProfile profile,
    required int maxLongestEdge,
    required int maxBase64Bytes,
    required int maxTotalBase64Bytes,
    required int maxImagesPerRequest,
    required int passThroughJpegWebpBytes,
    required int passThroughPngBytes,
    required List<int> jpegQualities,
    required int minDownscaleEdge,
    required Set<String> allowedPassThroughMimes,
  }) {
    final mimes = allowedPassThroughMimes.toList()..sort();
    return 'vi1|${target.name}|${profile.name}|$maxLongestEdge|'
        '$maxBase64Bytes|$maxTotalBase64Bytes|$maxImagesPerRequest|'
        '$passThroughJpegWebpBytes|$passThroughPngBytes|'
        '${jpegQualities.join('.')}|$minDownscaleEdge|${mimes.join(',')}';
  }
}

/// Result of normalizing one image.
class VisionImageEncoded {
  const VisionImageEncoded({
    required this.bytes,
    required this.mime,
    required this.width,
    required this.height,
    this.wasPassThrough = false,
    this.wasAlphaFlattened = false,
  });

  final Uint8List bytes;
  final String mime;
  final int width;
  final int height;
  final bool wasPassThrough;
  final bool wasAlphaFlattened;

  int get byteLength => bytes.length;
  int get base64Length => base64EncodedLength(bytes.length);
}

/// Structured, non-fatal codec failure. Callers degrade to a text placeholder
/// (or a skipped tool image) — never into a failed turn.
class VisionImageCodecException implements Exception {
  const VisionImageCodecException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => 'VisionImageCodecException($code): $message';
}

/// In-memory LRU for normalized vision images.
///
/// Process-local and bounded: image bytes are never persisted. Keys include
/// the spec cache tag so different targets/profiles cannot share stale bytes.
abstract final class VisionImageCache {
  VisionImageCache._();

  static const int maxEntries = 48;
  static const int maxBytes = 48 * 1024 * 1024;

  static final LinkedHashMap<String, VisionImageEncoded> _entries =
      LinkedHashMap<String, VisionImageEncoded>();
  static int _bytes = 0;

  static VisionImageEncoded? get(String key) {
    final value = _entries.remove(key);
    if (value == null) return null;
    _entries[key] = value;
    return value;
  }

  static void put(String key, VisionImageEncoded value) {
    if (value.byteLength > maxBytes) return;
    final previous = _entries.remove(key);
    if (previous != null) _bytes -= previous.byteLength;
    _entries[key] = value;
    _bytes += value.byteLength;
    while (_entries.length > maxEntries ||
        (_bytes > maxBytes && _entries.length > 1)) {
      final oldestKey = _entries.keys.first;
      final oldest = _entries.remove(oldestKey);
      if (oldest != null) _bytes -= oldest.byteLength;
    }
  }

  static void clear() {
    _entries.clear();
    _bytes = 0;
  }
}

/// Detects the real image MIME type from magic bytes (never from file name).
String? detectVisionImageMime(Uint8List bytes) {
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0D &&
      bytes[5] == 0x0A &&
      bytes[6] == 0x1A &&
      bytes[7] == 0x0A) {
    return 'image/png';
  }
  if (bytes.length >= 3 &&
      bytes[0] == 0xFF &&
      bytes[1] == 0xD8 &&
      bytes[2] == 0xFF) {
    return 'image/jpeg';
  }
  if (bytes.length >= 12 &&
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    return 'image/webp';
  }
  if (bytes.length >= 6) {
    final head = String.fromCharCodes(bytes.sublist(0, 6));
    if (head == 'GIF87a' || head == 'GIF89a') return 'image/gif';
  }
  if (bytes.length >= 2 && bytes[0] == 0x42 && bytes[1] == 0x4D) {
    return 'image/bmp';
  }
  return _detectIsoBmffMime(bytes);
}

String? _detectIsoBmffMime(Uint8List bytes) {
  if (bytes.length < 16) return null;
  if (bytes[4] != 0x66 ||
      bytes[5] != 0x74 ||
      bytes[6] != 0x79 ||
      bytes[7] != 0x70) {
    return null;
  }
  final boxSize =
      (bytes[0] << 24) | (bytes[1] << 16) | (bytes[2] << 8) | bytes[3];
  var end = bytes.length;
  if (boxSize >= 16 && boxSize < end) end = boxSize;
  if (end > bytes.length) end = bytes.length;
  String brandAt(int off) => String.fromCharCodes(bytes.sublist(off, off + 4));
  final brands = <String>{brandAt(8)};
  for (var off = 16; off + 4 <= end; off += 4) {
    brands.add(brandAt(off));
  }
  bool hasAny(Set<String> set) => brands.any(set.contains);
  if (hasAny(const {'avif', 'avis'})) return 'image/avif';
  // `heim`/`heis` are image-sequence HEIC brands; `hevm`/`hevs` are HEVC
  // sequence/multiview brands. They are all ISO-BMFF HEIF-family files and
  // belong to the same Gemini pass-through / Claude-OpenAI reject bucket.
  if (hasAny(const {
    'heic',
    'heix',
    'hevc',
    'hevx',
    'heim',
    'heis',
    'hevm',
    'hevs',
  })) {
    return 'image/heic';
  }
  if (hasAny(const {'mif1', 'msf1'})) return 'image/heif';
  return null;
}

/// Decodes, resizes and re-encodes vision images.
class VisionImageCodec {
  const VisionImageCodec();

  /// Raw input ceiling before decoding (tool profile default).
  static const int defaultMaxRawBytes = 12 * 1024 * 1024;

  Future<VisionImageEncoded> normalizeFile({
    required String path,
    required VisionImageTarget target,
    VisionImageProfile profile = VisionImageProfile.tool,
    String? modelId,
    int? maxRawBytesOverride,
  }) async {
    final spec = VisionImageSpec.resolve(
      target: target,
      profile: profile,
      modelId: modelId,
    );
    final effectiveMaxRawBytes = maxRawBytesOverride ?? spec.maxRawBytes;
    final file = File(path);
    final FileStat stat;
    try {
      stat = await file.stat();
    } catch (_) {
      throw const VisionImageCodecException(
        'image_not_found',
        'The image file could not be read.',
      );
    }
    if (stat.type != FileSystemEntityType.file) {
      throw const VisionImageCodecException(
        'image_not_found',
        'The image path is not a regular file.',
      );
    }
    if (stat.size <= 0) {
      throw const VisionImageCodecException(
        'image_unsupported_format',
        'The image file is empty.',
      );
    }
    if (stat.size > effectiveMaxRawBytes) {
      throw VisionImageCodecException(
        'image_too_large',
        'The image is larger than ${effectiveMaxRawBytes ~/ (1024 * 1024)} MB.',
      );
    }

    final normalizedPath = p.normalize(path).replaceAll('\\', '/');
    final cacheKey =
        'file|$normalizedPath|${stat.modified.millisecondsSinceEpoch}|'
        '${stat.size}|${spec.cacheTag}|$effectiveMaxRawBytes';
    final cached = VisionImageCache.get(cacheKey);
    if (cached != null) return cached;

    final Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } catch (_) {
      throw const VisionImageCodecException(
        'image_not_found',
        'The image file could not be read.',
      );
    }

    final encoded = await _normalizeBytesWithSpec(bytes, spec);
    VisionImageCache.put(cacheKey, encoded);
    return encoded;
  }

  Future<VisionImageEncoded> normalizeBytes({
    required Uint8List bytes,
    required VisionImageTarget target,
    VisionImageProfile profile = VisionImageProfile.tool,
    String? modelId,
    int? maxRawBytesOverride,
  }) async {
    final spec = VisionImageSpec.resolve(
      target: target,
      profile: profile,
      modelId: modelId,
    );
    final effectiveMaxRawBytes = maxRawBytesOverride ?? spec.maxRawBytes;
    if (bytes.isEmpty) {
      throw const VisionImageCodecException(
        'image_unsupported_format',
        'The image is empty.',
      );
    }
    if (bytes.length > effectiveMaxRawBytes) {
      throw VisionImageCodecException(
        'image_too_large',
        'The image is larger than ${effectiveMaxRawBytes ~/ (1024 * 1024)} MB.',
      );
    }
    final digest = sha256.convert(bytes).toString();
    final cacheKey = 'mem|$digest|${spec.cacheTag}|$effectiveMaxRawBytes';
    final cached = VisionImageCache.get(cacheKey);
    if (cached != null) return cached;

    final encoded = await _normalizeBytesWithSpec(bytes, spec);
    VisionImageCache.put(cacheKey, encoded);
    return encoded;
  }

  Future<VisionImageEncoded> _normalizeBytesWithSpec(
    Uint8List bytes,
    VisionImageSpec spec,
  ) async {
    final mime = detectVisionImageMime(bytes);
    if (mime == null) {
      throw const VisionImageCodecException(
        'image_unsupported_format',
        'The image format is not supported.',
      );
    }

    if (mime == 'image/heic' || mime == 'image/heif') {
      if (!spec.allowedPassThroughMimes.contains(mime)) {
        throw const VisionImageCodecException(
          'image_unsupported_format',
          'HEIC/HEIF is not supported by this provider target.',
        );
      }
      if (base64EncodedLength(bytes.length) > spec.maxBase64Bytes) {
        throw const VisionImageCodecException(
          'image_too_large',
          'The HEIC/HEIF image exceeds the provider size limit.',
        );
      }
      return VisionImageEncoded(
        bytes: bytes,
        mime: mime,
        width: 0,
        height: 0,
        wasPassThrough: true,
      );
    }

    final decoder = img.findDecoderForData(bytes);
    if (decoder == null) {
      throw const VisionImageCodecException(
        'image_unsupported_format',
        'The image format is not supported.',
      );
    }
    final info = _readDecodeInfo(decoder, bytes);
    if (info == null || info.width <= 0 || info.height <= 0) {
      throw const VisionImageCodecException(
        'image_unsupported_format',
        'The image format is not supported.',
      );
    }
    final width = info.width;
    final height = info.height;
    if (math.max(width, height) > 16384 || width * height > 64000000) {
      throw VisionImageCodecException(
        'image_too_many_pixels',
        'The image dimensions ${width}x$height exceed the pixel limit.',
      );
    }
    final numFrames = info.numFrames;

    var needsRotate = false;
    if (mime == 'image/jpeg') {
      try {
        final orientation = img.decodeJpgExif(bytes)?.imageIfd.orientation;
        needsRotate = orientation != null && orientation != 1;
      } catch (_) {
        needsRotate = false;
      }
    }

    Uint8List? candidateOriginal;
    var webpClean = false;
    if (mime == 'image/jpeg') {
      candidateOriginal = _stripJpegMetadataWhitelist(bytes);
    } else if (mime == 'image/png') {
      candidateOriginal = _stripPngMetadataChunks(bytes);
    } else if (mime == 'image/webp') {
      final state = _webpHasNoMetadataChunks(bytes);
      webpClean = state == true;
      if (webpClean) candidateOriginal = bytes;
    }

    final allowsFormat = spec.allowedPassThroughMimes.contains(mime);
    if (allowsFormat &&
        numFrames <= 1 &&
        math.max(width, height) <= spec.maxLongestEdge &&
        !needsRotate &&
        base64EncodedLength(bytes.length) <= spec.maxBase64Bytes) {
      final isCompact = mime == 'image/png'
          ? bytes.length <= spec.passThroughPngBytes
          : bytes.length <= spec.passThroughJpegWebpBytes;
      if (isCompact) {
        if (mime == 'image/webp') {
          if (webpClean) {
            return VisionImageEncoded(
              bytes: bytes,
              mime: mime,
              width: width,
              height: height,
              wasPassThrough: true,
            );
          }
        } else if (candidateOriginal != null &&
            base64EncodedLength(candidateOriginal.length) <=
                spec.maxBase64Bytes) {
          return VisionImageEncoded(
            bytes: candidateOriginal,
            mime: mime,
            width: width,
            height: height,
            wasPassThrough: true,
          );
        }
      }
    }

    final result = await _runNormalization(
      bytes: bytes,
      mime: mime,
      spec: spec,
      needsRotate: needsRotate,
      originalWidth: width,
      originalHeight: height,
      numFrames: numFrames,
      candidateOriginal: candidateOriginal,
    );
    return VisionImageEncoded(
      bytes: result.$1,
      mime: result.$2,
      width: result.$3,
      height: result.$4,
      wasPassThrough: result.$5,
      wasAlphaFlattened: result.$6,
    );
  }
}

/// Header-only decode info reader (never decodes pixel data).
({int width, int height, int numFrames})? _readDecodeInfo(
  dynamic decoder,
  Uint8List bytes,
) {
  try {
    final info = decoder.startDecode(bytes);
    if (info == null) return null;
    return (
      width: info.width as int,
      height: info.height as int,
      numFrames: info.numFrames as int,
    );
  } catch (_) {
    return null;
  }
}

Future<(Uint8List, String, int, int, bool, bool)> _runNormalization({
  required Uint8List bytes,
  required String mime,
  required VisionImageSpec spec,
  required bool needsRotate,
  required int originalWidth,
  required int originalHeight,
  required int numFrames,
  required Uint8List? candidateOriginal,
}) async {
  final qualities = List<int>.unmodifiable(spec.jpegQualities);
  final maxLongestEdge = spec.maxLongestEdge;
  final maxBase64Bytes = spec.maxBase64Bytes;
  final minDownscaleEdge = spec.minDownscaleEdge;
  try {
    return await Isolate.run(
      () => _normalizeImageWork(
        bytes,
        mime,
        maxLongestEdge,
        maxBase64Bytes,
        qualities,
        minDownscaleEdge,
        needsRotate,
        originalWidth,
        originalHeight,
        numFrames,
        candidateOriginal,
      ),
    );
  } on VisionImageCodecException {
    rethrow;
  } catch (e) {
    // Never re-run a failing or OOM-prone decode synchronously on the UI
    // isolate; fail cleanly so callers degrade to a text placeholder.
    throw VisionImageCodecException(
      'image_encode_failed',
      'Image normalization failed in worker isolate: $e',
    );
  }
}

/// Top-level so it can run in an isolate. Decodes frame 0, bakes orientation,
/// downscales, flattens opaque alpha, then walks the quality ladder using the
/// base64-encoded limit. Returns a sendable record.
(Uint8List, String, int, int, bool, bool) _normalizeImageWork(
  Uint8List bytes,
  String mime,
  int maxLongestEdge,
  int maxBase64Bytes,
  List<int> jpegQualities,
  int minDownscaleEdge,
  bool needsRotate,
  int originalWidth,
  int originalHeight,
  int numFrames,
  Uint8List? candidateOriginal,
) {
  final decoder = img.findDecoderForData(bytes);
  if (decoder == null) {
    throw const VisionImageCodecException(
      'image_unsupported_format',
      'The image format is not supported.',
    );
  }
  img.Image? decoded;
  try {
    decoder.startDecode(bytes);
    decoded = decoder.decodeFrame(0);
  } catch (_) {
    decoded = null;
  }
  if (decoded == null) {
    throw const VisionImageCodecException(
      'image_unsupported_format',
      'The image format is not supported.',
    );
  }

  var image = decoded;
  try {
    if (needsRotate || mime == 'image/jpeg') {
      // package:image's JPEG decoder already applies EXIF orientation (and
      // clears it). For any decoder that still carries an orientation tag,
      // bakeOrientation handles it; otherwise this is a cheap no-op copy.
      image = img.bakeOrientation(image);
    }
  } catch (_) {
    // Orientation metadata is best-effort; a decode failure below still
    // catches truly unusable images.
  }

  var resized = false;
  final downscaled = _downscaleTo(image, maxLongestEdge);
  if (downscaled.width != image.width || downscaled.height != image.height) {
    resized = true;
  }
  image = downscaled;

  var alphaFlattened = false;
  final flattened = _flattenEffectivelyOpaqueAlpha(image);
  if (image.hasAlpha && !flattened.hasAlpha) alphaFlattened = true;
  image = flattened;

  var current = image;
  var qualityIndex = 0;
  while (true) {
    final hasAlpha = current.hasAlpha;
    final Uint8List encoded;
    try {
      encoded = hasAlpha
          ? img.encodePng(current)
          : img.encodeJpg(
              current,
              quality: jpegQualities.isEmpty
                  ? 90
                  : jpegQualities[qualityIndex.clamp(
                      0,
                      jpegQualities.length - 1,
                    )],
            );
    } catch (_) {
      throw const VisionImageCodecException(
        'image_encode_failed',
        'The image could not be re-encoded.',
      );
    }

    if (base64EncodedLength(encoded.length) <= maxBase64Bytes) {
      if (!resized &&
          !needsRotate &&
          numFrames <= 1 &&
          candidateOriginal != null &&
          base64EncodedLength(candidateOriginal.length) <= maxBase64Bytes &&
          candidateOriginal.length <= encoded.length) {
        return (
          candidateOriginal,
          mime,
          originalWidth,
          originalHeight,
          true,
          false,
        );
      }
      return (
        encoded,
        hasAlpha ? 'image/png' : 'image/jpeg',
        current.width,
        current.height,
        false,
        alphaFlattened,
      );
    }

    final longest = math.max(current.width, current.height);
    if (!hasAlpha) {
      if (qualityIndex < jpegQualities.length - 1) {
        qualityIndex++;
        continue;
      }
      if (longest > minDownscaleEdge) {
        final nextEdge = math.max(minDownscaleEdge, (longest * 0.75).round());
        final next = _downscaleTo(current, nextEdge);
        if (next.width == current.width && next.height == current.height) {
          throw VisionImageCodecException(
            'image_too_large',
            'The image could not be reduced below the provider size limit.',
          );
        }
        current = next;
        resized = true;
        qualityIndex = 0;
        continue;
      }
      throw VisionImageCodecException(
        'image_too_large',
        'The image could not be reduced below the provider size limit.',
      );
    }

    // True-alpha PNG has no quality knob: shrink to the minimum edge first,
    // then fall back to a white-background JPEG so it never dead-ends.
    if (longest > minDownscaleEdge) {
      final nextEdge = math.max(minDownscaleEdge, (longest * 0.75).round());
      current = _downscaleTo(current, nextEdge);
      resized = true;
      continue;
    }
    current = _compositeOnWhite(current);
    alphaFlattened = true;
    qualityIndex = 0;
  }
}

/// Drops an alpha channel that carries no meaningful transparency.
img.Image _flattenEffectivelyOpaqueAlpha(img.Image image) {
  if (!image.hasAlpha) return image;
  final total = image.width * image.height;
  if (total <= 0) return image;
  final maxAlpha = image.maxChannelValue;
  if (maxAlpha <= 0) return image;
  final opaqueFloor = maxAlpha * 0.8;
  var semiOpaque = 0;
  for (final pixel in image) {
    final a = pixel.a;
    if (a < opaqueFloor) return image;
    if (a < maxAlpha) semiOpaque++;
  }
  if (semiOpaque > total * 0.01) return image;
  return image.convert(numChannels: 3);
}

img.Image _compositeOnWhite(img.Image image) {
  final out = img.Image(
    width: image.width,
    height: image.height,
    numChannels: 3,
  );
  final maxOut = out.maxChannelValue;
  for (final pixel in image) {
    final a = pixel.aNormalized.clamp(0.0, 1.0);
    final r = (pixel.rNormalized * a + (1 - a)).clamp(0.0, 1.0);
    final g = (pixel.gNormalized * a + (1 - a)).clamp(0.0, 1.0);
    final b = (pixel.bNormalized * a + (1 - a)).clamp(0.0, 1.0);
    out.setPixelRgb(
      pixel.x,
      pixel.y,
      (r * maxOut).round(),
      (g * maxOut).round(),
      (b * maxOut).round(),
    );
  }
  return out;
}

img.Image _downscaleTo(img.Image image, int maxEdge) {
  final longest = math.max(image.width, image.height);
  if (longest <= maxEdge || longest <= 0) return image;
  final scale = maxEdge / longest;
  final width = math.max(1, (image.width * scale).round());
  final height = math.max(1, (image.height * scale).round());
  return img.copyResize(
    image,
    width: width,
    height: height,
    interpolation: img.Interpolation.average,
  );
}

/// Lossless JPEG metadata strip using a strict marker whitelist.
///
/// Keeps SOI, APP0 (JFIF), APP2 only when it carries the ICC_PROFILE prefix,
/// DQT, DHT, DRI, SOF*, SOS + entropy stream. Drops APP1 (EXIF/XMP), other
/// APPn (IPTC, MPF etc.) and COM. Returns null
/// on any unexpected structure so the caller falls back to a full re-encode.
Uint8List? _stripJpegMetadataWhitelist(Uint8List bytes) {
  if (bytes.length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8) {
    return null;
  }
  final out = BytesBuilder(copy: false);
  out.add(<int>[0xFF, 0xD8]);
  var i = 2;
  while (i < bytes.length) {
    if (bytes[i] != 0xFF) return null;
    final markerStart = i;
    while (i < bytes.length && bytes[i] == 0xFF) {
      i++;
    }
    if (i >= bytes.length) return null;
    final marker = bytes[i];
    i++;
    if (marker == 0xD9) {
      return null;
    }
    if (marker == 0x00) return null;
    if (marker == 0x08) return null;
    if (marker == 0x01 || (marker >= 0xD0 && marker <= 0xD7)) {
      out.add(bytes.sublist(markerStart, i));
      continue;
    }
    if (i + 2 > bytes.length) return null;
    final len = (bytes[i] << 8) | bytes[i + 1];
    if (len < 2 || i + len > bytes.length) return null;
    final segEnd = i + len;
    if (marker == 0xDA) {
      out.add(bytes.sublist(markerStart, bytes.length));
      return out.takeBytes();
    }
    final isIccProfile =
        marker == 0xE2 &&
        _segmentStartsWithAscii(bytes, i + 2, segEnd, 'ICC_PROFILE\u0000');
    final keep =
        marker == 0xE0 ||
        isIccProfile ||
        marker == 0xDB ||
        marker == 0xC4 ||
        marker == 0xDD ||
        (marker >= 0xC0 && marker <= 0xCF);
    if (keep) {
      out.add(bytes.sublist(markerStart, segEnd));
    } else if (((marker >= 0xE0 && marker <= 0xEF) || marker == 0xFE)) {
      // Metadata APPn segment / COM comment: drop.
    } else {
      return null;
    }
    i = segEnd;
  }
  return null;
}

bool _segmentStartsWithAscii(
  Uint8List bytes,
  int start,
  int end,
  String prefix,
) {
  if (start < 0 || end > bytes.length || end - start < prefix.length) {
    return false;
  }
  for (var i = 0; i < prefix.length; i++) {
    if (bytes[start + i] != prefix.codeUnitAt(i)) return false;
  }
  return true;
}

const Set<String> _pngMetadataChunkTypes = <String>{
  'eXIf',
  'tEXt',
  'iTXt',
  'zTXt',
  'tIME',
};

/// Lossless PNG metadata strip: copies every chunk verbatim except known
/// metadata chunk types. Returns null on malformed chunk structure.
Uint8List? _stripPngMetadataChunks(Uint8List bytes) {
  if (bytes.length < 8) return null;
  const signature = <int>[137, 80, 78, 71, 13, 10, 26, 10];
  for (var i = 0; i < 8; i++) {
    if (bytes[i] != signature[i]) return null;
  }
  final out = BytesBuilder(copy: false);
  out.add(signature);
  var offset = 8;
  var sawIhdr = false;
  var sawIend = false;
  while (offset + 12 <= bytes.length) {
    final len =
        (bytes[offset] << 24) |
        (bytes[offset + 1] << 16) |
        (bytes[offset + 2] << 8) |
        bytes[offset + 3];
    if (len < 0 || len > 0x7FFFFFFF) return null;
    final total = 12 + len;
    if (offset + total > bytes.length) return null;
    final type = String.fromCharCodes(bytes.sublist(offset + 4, offset + 8));
    if (!sawIhdr) {
      if (type != 'IHDR') return null;
      sawIhdr = true;
    }
    if (!_pngMetadataChunkTypes.contains(type)) {
      out.add(bytes.sublist(offset, offset + total));
    }
    offset += total;
    if (type == 'IEND') {
      sawIend = true;
      break;
    }
  }
  if (!sawIhdr || !sawIend) return null;
  return out.takeBytes();
}

/// Scans WebP RIFF chunks. Returns true when the container has no EXIF/XMP
/// metadata chunk, false when metadata is present, null on malformed input.
bool? _webpHasNoMetadataChunks(Uint8List bytes) {
  if (bytes.length < 12) return null;
  if (bytes[0] != 0x52 ||
      bytes[1] != 0x49 ||
      bytes[2] != 0x46 ||
      bytes[3] != 0x46) {
    return null;
  }
  if (bytes[8] != 0x57 ||
      bytes[9] != 0x45 ||
      bytes[10] != 0x42 ||
      bytes[11] != 0x50) {
    return null;
  }
  var offset = 12;
  var hasMetadata = false;
  while (offset + 8 <= bytes.length) {
    final fourcc = String.fromCharCodes(bytes.sublist(offset, offset + 4));
    final size =
        bytes[offset + 4] |
        (bytes[offset + 5] << 8) |
        (bytes[offset + 6] << 16) |
        (bytes[offset + 7] << 24);
    if (size < 0) return null;
    final padded = size + (size & 1);
    if (offset + 8 + padded > bytes.length) return null;
    if (fourcc == 'EXIF' || fourcc == 'XMP ') hasMetadata = true;
    offset += 8 + padded;
  }
  if (offset != bytes.length) return null;
  return !hasMetadata;
}
