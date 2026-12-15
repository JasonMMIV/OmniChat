// Trust boundary for `generate_image`'s optional `images` argument.
//
// This is the "model → image-to-image API" direction. It is deliberately
// separate from `ToolImagePolicy`, which governs the opposite direction
// (tool result → model vision part). Both read the same exact-path ledger.
//
// Allowed sources:
//   * a canonical path inside the conversation workspace;
//   * an exact path recorded in `ToolImageAccessLedger` (a previous
//     generate_image result, or an image the user approved for reading);
//   * a path attached to the *current* user message (`[image:<path>]` markers).
//
// The app images directory is never added as a root: a stale or crafted marker
// must not be able to read another conversation's image by path shape.

import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../api/image_generation_result.dart';
import '../file/generated_image_store.dart';

class ImageToolSourceException implements Exception {
  const ImageToolSourceException(this.code, [this.detail = '']);

  final String code;
  final String detail;

  @override
  String toString() => detail.isEmpty
      ? 'ImageToolSourceException($code)'
      : 'ImageToolSourceException($code): $detail';
}

/// One validated source image.
class ImageToolSource {
  const ImageToolSource({
    required this.requestedPath,
    required this.canonicalPath,
    required this.mime,
    required this.width,
    required this.height,
    required this.sizeBytes,
  });

  final String requestedPath;
  final String canonicalPath;
  final String mime;
  final int width;
  final int height;
  final int sizeBytes;
}

class ImageToolSourcePolicy {
  ImageToolSourcePolicy({
    this.workspaceRoot,
    this.trustedPaths = const <String>{},
    this.currentUserImagePaths = const <String>[],
    this.enabled = true,
  });

  final String? workspaceRoot;
  final Set<String> trustedPaths;
  final List<String> currentUserImagePaths;
  final bool enabled;

  /// Canonical workspace root, resolved once per policy instance. Windows temp
  /// paths and symlinks otherwise compare unequal to their canonical form.
  String? _canonicalRoot;

  /// Resolves one raw model-supplied path. Throws [ImageToolSourceException]
  /// with a stable code on any refusal.
  Future<ImageToolSource> resolve(String rawPath) async {
    if (!enabled) {
      throw const ImageToolSourceException('image_source_not_allowed');
    }
    final raw = rawPath.trim();
    if (raw.isEmpty || raw.contains('\u0000')) {
      throw const ImageToolSourceException('image_source_not_found');
    }
    final lower = raw.toLowerCase();
    if (lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        lower.startsWith('data:') ||
        lower.startsWith('file:') ||
        raw.startsWith('\\\\')) {
      throw const ImageToolSourceException('image_source_not_allowed');
    }

    final file = File(raw);
    if (!await file.exists()) {
      throw const ImageToolSourceException('image_source_not_found');
    }
    final String canonical;
    try {
      canonical = await file.resolveSymbolicLinks();
    } on FileSystemException catch (e) {
      throw ImageToolSourceException('image_source_not_found', e.message);
    }

    final canonicalFile = File(canonical);
    final stat = await canonicalFile.stat();
    if (stat.type != FileSystemEntityType.file) {
      throw const ImageToolSourceException('image_source_not_found');
    }
    if (stat.size > GeneratedImageStore.maxBytes) {
      throw const ImageToolSourceException('image_source_too_large');
    }

    await _resolveRoot();
    if (!_isAllowed(raw, canonical)) {
      throw const ImageToolSourceException('image_source_not_allowed');
    }

    final Uint8List bytes;
    try {
      bytes = await canonicalFile.readAsBytes();
    } on FileSystemException catch (e) {
      throw ImageToolSourceException('image_source_not_found', e.message);
    }
    if (bytes.length > GeneratedImageStore.maxBytes) {
      throw const ImageToolSourceException('image_source_too_large');
    }
    final mime = detectImageMime(bytes);
    if (mime == null) {
      throw const ImageToolSourceException('image_source_unsupported');
    }
    final dims = GeneratedImageStore.dimensionsOf(bytes);
    if (dims == null) {
      throw const ImageToolSourceException('image_source_unsupported');
    }
    if (!GeneratedImageStore.withinLimits(bytes.length, dims.$1, dims.$2)) {
      throw const ImageToolSourceException('image_source_too_large');
    }

    return ImageToolSource(
      requestedPath: raw,
      canonicalPath: canonical,
      mime: mime,
      width: dims.$1,
      height: dims.$2,
      sizeBytes: bytes.length,
    );
  }

  Future<void> _resolveRoot() async {
    if (_canonicalRoot != null) return;
    final root = (workspaceRoot ?? '').trim();
    if (root.isEmpty) return;
    try {
      _canonicalRoot = await Directory(root).resolveSymbolicLinks();
    } on FileSystemException {
      _canonicalRoot = p.absolute(root);
    }
  }

  bool _isAllowed(String raw, String canonical) {
    final canonicalKey = _normalize(canonical);
    final rawKey = _normalize(raw);
    final root = (workspaceRoot ?? '').trim();
    if (root.isNotEmpty) {
      final rootKey = _normalize(_canonicalRoot ?? p.absolute(root));
      if (p.equals(canonicalKey, rootKey) ||
          p.isWithin(rootKey, canonicalKey)) {
        return true;
      }
    }
    for (final trusted in trustedPaths) {
      if (_normalize(trusted) == canonicalKey ||
          _normalize(trusted) == rawKey) {
        return true;
      }
    }
    for (final attached in currentUserImagePaths) {
      if (_normalize(attached) == canonicalKey ||
          _normalize(attached) == rawKey) {
        return true;
      }
    }
    return false;
  }

  static String _normalize(String value) {
    final normalized = p.normalize(value.trim().replaceAll('\\', '/'));
    return Platform.isWindows ? normalized.toLowerCase() : normalized;
  }
}
