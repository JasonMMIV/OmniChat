import 'dart:math' as math;

import 'sketch_document.dart';

enum SketchExportFormat { png, jpeg }

class SketchExportSpec {
  const SketchExportSpec({
    required this.width,
    required this.height,
    required this.format,
    this.quality = SketchExportPolicy.jpegQuality,
  });

  final int width;
  final int height;
  final SketchExportFormat format;
  final int quality;

  int get longSide => math.max(width, height);

  @override
  bool operator ==(Object other) =>
      other is SketchExportSpec &&
      other.width == width &&
      other.height == height &&
      other.format == format &&
      other.quality == quality;

  @override
  int get hashCode => Object.hash(width, height, format, quality);

  @override
  String toString() =>
      'SketchExportSpec($width x $height, ${format.name}, q=$quality)';
}

/// Paper ratio choices exposed in the editor.
enum SketchPaperRatio {
  square,
  landscape4x3,
  portrait3x4,
  wide16x9,
  tall9x16,
  fitScreen,
}

/// Crop aspect ratio choices exposed while cropping a background image.
enum SketchCropRatio {
  free,
  original,
  square,
  landscape4x3,
  portrait3x4,
  wide16x9,
  tall9x16,
}

class SketchExportPolicy {
  SketchExportPolicy._();

  static const double blankPaperLongSide = 1536.0;
  static const double maxBackgroundLongSide = 2048.0;
  static const double fallbackLongSide = 1536.0;
  static const int maxOutputBytes = 12 * 1024 * 1024;
  static const int jpegQuality = 90;

  static double? explicitAspectRatio(SketchPaperRatio ratio) {
    switch (ratio) {
      case SketchPaperRatio.square:
        return 1.0;
      case SketchPaperRatio.landscape4x3:
        return 4 / 3;
      case SketchPaperRatio.portrait3x4:
        return 3 / 4;
      case SketchPaperRatio.wide16x9:
        return 16 / 9;
      case SketchPaperRatio.tall9x16:
        return 9 / 16;
      case SketchPaperRatio.fitScreen:
        return null;
    }
  }

  static double resolveAspectRatio(
    SketchPaperRatio ratio, {
    required double fitAspectRatio,
  }) {
    final explicit = explicitAspectRatio(ratio);
    if (explicit != null) return explicit;
    if (!fitAspectRatio.isFinite || fitAspectRatio <= 0) return 1.0;
    return fitAspectRatio;
  }

  /// Target aspect ratio (width / height) for [ratio], or null for freeform.
  static double? cropAspectRatio(
    SketchCropRatio ratio, {
    required double originalAspectRatio,
  }) {
    switch (ratio) {
      case SketchCropRatio.free:
        return null;
      case SketchCropRatio.original:
        return originalAspectRatio.isFinite && originalAspectRatio > 0
            ? originalAspectRatio
            : 1.0;
      case SketchCropRatio.square:
        return 1.0;
      case SketchCropRatio.landscape4x3:
        return 4 / 3;
      case SketchCropRatio.portrait3x4:
        return 3 / 4;
      case SketchCropRatio.wide16x9:
        return 16 / 9;
      case SketchCropRatio.tall9x16:
        return 9 / 16;
    }
  }

  /// Blank paper logical size; the long side is [longSide].
  static ({double width, double height}) blankPaperSize(
    double aspectRatio, {
    double longSide = blankPaperLongSide,
  }) {
    final aspect = aspectRatio.isFinite && aspectRatio > 0 ? aspectRatio : 1.0;
    if (aspect >= 1) {
      return (width: longSide, height: longSide / aspect);
    }
    return (width: longSide * aspect, height: longSide);
  }

  /// Export spec for a document:
  /// - blank paper: PNG, long side 1536
  /// - photo background: JPEG q90, follows decoded/cropped pixels (≤2048)
  static SketchExportSpec forDocument(SketchDocument doc) {
    final paper = doc.paper;
    final bgSrc = paper.effectiveBackgroundSrcRect;
    if (bgSrc != null && bgSrc.width > 0 && bgSrc.height > 0) {
      final w = bgSrc.width;
      final h = bgSrc.height;
      final longSide = math.max(w, h);
      final scale = longSide > maxBackgroundLongSide
          ? maxBackgroundLongSide / longSide
          : 1.0;
      final outW = math.max(1, (w * scale).round());
      final outH = math.max(1, (h * scale).round());
      return SketchExportSpec(
        width: outW,
        height: outH,
        format: SketchExportFormat.jpeg,
        quality: jpegQuality,
      );
    }
    final aspect = paper.width / (paper.height <= 0 ? 1 : paper.height);
    final size = blankPaperSize(aspect);
    return SketchExportSpec(
      width: math.max(1, size.width.round()),
      height: math.max(1, size.height.round()),
      format: SketchExportFormat.png,
    );
  }

  /// Downgrade plan when the first export exceeds [maxOutputBytes]:
  /// scale down to 1536 long side and/or switch to JPEG q90.
  /// Returns null when no further downgrade is possible.
  static SketchExportSpec? fallbackFor(
    SketchDocument doc,
    SketchExportSpec first,
  ) {
    final longSide = first.longSide.toDouble();
    if (first.format == SketchExportFormat.jpeg &&
        longSide <= fallbackLongSide + 0.5) {
      return null;
    }
    final target = math.min(fallbackLongSide, longSide);
    final aspect =
        doc.paper.width / (doc.paper.height <= 0 ? 1 : doc.paper.height);
    final size = blankPaperSize(aspect, longSide: target);
    return SketchExportSpec(
      width: math.max(1, size.width.round()),
      height: math.max(1, size.height.round()),
      format: SketchExportFormat.jpeg,
      quality: jpegQuality,
    );
  }
}
