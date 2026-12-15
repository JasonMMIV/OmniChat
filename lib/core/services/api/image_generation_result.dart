// Structured result of a generate_image call (P0 image tool).
//
// The tool layer needs the raw bytes + MIME + the dimensions of the chosen
// model, not a Markdown snippet: `_openAIImagesResponseToMarkdown` writes files
// itself and cannot set the exact-path ledger. This module is the single
// public value object shared by ChatApiService and the tool handler.

import 'dart:typed_data';

/// One decoded image returned by the Images API.
class GeneratedImagePayload {
  const GeneratedImagePayload({
    required this.bytes,
    required this.mime,
    this.providerModelId = '',
  });

  final Uint8List bytes;
  final String mime;

  /// Model id reported by the provider, when it reports one.
  final String providerModelId;
}

/// A tool-facing image error code (see the plan's error table).
class ImageToolException implements Exception {
  const ImageToolException(this.code, [this.detail = '']);

  /// Stable machine code, e.g. `image_generation_failed`.
  final String code;

  /// Optional provider message (already clipped by the caller that builds it).
  final String detail;

  @override
  String toString() => detail.isEmpty
      ? 'ImageToolException($code)'
      : 'ImageToolException($code): $detail';
}

/// Detects PNG / JPEG / WebP from the file's magic bytes. Returns null for any
/// other payload (SVG, GIF, AVIF, plain text, …).
String? detectImageMime(Uint8List bytes) {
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
  return null;
}

/// Normalizes a declared MIME (`image/jpg`, charset suffixes, …) to one of the
/// three accepted output types. Returns null when unsupported.
String? normalizeImageMime(String? raw) {
  final value = (raw ?? '').trim().toLowerCase();
  if (value.isEmpty) return null;
  final base = value.split(';').first.trim();
  switch (base) {
    case 'image/png':
      return 'image/png';
    case 'image/jpeg':
    case 'image/jpg':
      return 'image/jpeg';
    case 'image/webp':
      return 'image/webp';
    default:
      return null;
  }
}

/// File extension for a supported MIME (defaults to png).
String imageExtensionForMime(String mime) {
  switch (mime.toLowerCase()) {
    case 'image/jpeg':
      return 'jpg';
    case 'image/webp':
      return 'webp';
    default:
      return 'png';
  }
}
