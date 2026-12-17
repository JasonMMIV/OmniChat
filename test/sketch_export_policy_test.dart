import 'package:flutter_test/flutter_test.dart';
import 'package:OmniChat/core/services/sketch/sketch_document.dart';
import 'package:OmniChat/core/services/sketch/sketch_export_policy.dart';

void main() {
  test('blank paper exports PNG with long side 1536', () {
    final doc = SketchDocument(
      paper: const SketchPaper(width: 1536, height: 1536),
    );
    final spec = SketchExportPolicy.forDocument(doc);
    expect(spec.format, SketchExportFormat.png);
    expect(spec.width, 1536);
    expect(spec.height, 1536);

    final landscape = SketchDocument(
      paper: const SketchPaper(width: 1536, height: 1152),
    );
    final landSpec = SketchExportPolicy.forDocument(landscape);
    expect(landSpec.format, SketchExportFormat.png);
    expect(landSpec.width, 1536);
    expect(landSpec.height, 1152);
  });

  test('photo background exports JPEG q90 following decoded pixels', () {
    final small = SketchDocument(
      paper: const SketchPaper(
        width: 1600,
        height: 1200,
        backgroundPath: '/tmp/a.jpg',
        backgroundPixelWidth: 1600,
        backgroundPixelHeight: 1200,
      ),
    );
    final smallSpec = SketchExportPolicy.forDocument(small);
    expect(smallSpec.format, SketchExportFormat.jpeg);
    expect(smallSpec.quality, 90);
    expect(smallSpec.width, 1600);
    expect(smallSpec.height, 1200);

    final huge = SketchDocument(
      paper: const SketchPaper(
        width: 2048,
        height: 1536,
        backgroundPath: '/tmp/b.jpg',
        backgroundPixelWidth: 4000,
        backgroundPixelHeight: 3000,
      ),
    );
    final hugeSpec = SketchExportPolicy.forDocument(huge);
    expect(hugeSpec.format, SketchExportFormat.jpeg);
    expect(hugeSpec.width, 2048);
    expect(hugeSpec.height, 1536);
  });

  test('paper ratios resolve explicit and fit-screen aspects', () {
    expect(
      SketchExportPolicy.explicitAspectRatio(SketchPaperRatio.square),
      1.0,
    );
    expect(
      SketchExportPolicy.explicitAspectRatio(SketchPaperRatio.landscape4x3),
      closeTo(4 / 3, 1e-9),
    );
    expect(
      SketchExportPolicy.explicitAspectRatio(SketchPaperRatio.portrait3x4),
      closeTo(3 / 4, 1e-9),
    );
    expect(
      SketchExportPolicy.explicitAspectRatio(SketchPaperRatio.fitScreen),
      isNull,
    );
    expect(
      SketchExportPolicy.resolveAspectRatio(
        SketchPaperRatio.fitScreen,
        fitAspectRatio: 1.5,
      ),
      1.5,
    );
    expect(
      SketchExportPolicy.resolveAspectRatio(
        SketchPaperRatio.square,
        fitAspectRatio: 1.5,
      ),
      1.0,
    );
  });

  test('blankPaperSize keeps the long side at 1536', () {
    final square = SketchExportPolicy.blankPaperSize(1.0);
    expect(square.width, 1536);
    expect(square.height, 1536);
    final portrait = SketchExportPolicy.blankPaperSize(0.5);
    expect(portrait.height, 1536);
    expect(portrait.width, closeTo(768, 1e-9));
    final landscape = SketchExportPolicy.blankPaperSize(2.0);
    expect(landscape.width, 1536);
    expect(landscape.height, closeTo(768, 1e-9));
  });

  test('12 MB fallback downgrades to JPEG 1536 then gives up', () {
    expect(SketchExportPolicy.maxOutputBytes, 12 * 1024 * 1024);
    final blank = SketchDocument(
      paper: const SketchPaper(width: 1536, height: 1536),
    );
    final first = SketchExportPolicy.forDocument(blank);
    final fallback = SketchExportPolicy.fallbackFor(blank, first);
    expect(fallback, isNotNull);
    expect(fallback!.format, SketchExportFormat.jpeg);
    expect(fallback.width, 1536);
    expect(fallback.height, 1536);
    expect(fallback.quality, 90);
    expect(SketchExportPolicy.fallbackFor(blank, fallback), isNull);

    final photo = SketchDocument(
      paper: const SketchPaper(
        width: 2048,
        height: 1536,
        backgroundPath: '/tmp/a.jpg',
        backgroundPixelWidth: 2048,
        backgroundPixelHeight: 1536,
      ),
    );
    final photoFirst = SketchExportPolicy.forDocument(photo);
    final photoFallback = SketchExportPolicy.fallbackFor(photo, photoFirst);
    expect(photoFallback, isNotNull);
    expect(photoFallback!.format, SketchExportFormat.jpeg);
    expect(photoFallback.longSide, 1536);
    expect(photoFallback.width, 1536);
    expect(photoFallback.height, 1152);
  });

  test('cropped photo exports JPEG at cropped source dimensions (≤2048)', () {
    final cropped = SketchDocument(
      paper: const SketchPaper(
        width: 800,
        height: 600,
        backgroundPath: '/tmp/a.jpg',
        backgroundPixelWidth: 3200,
        backgroundPixelHeight: 2400,
        backgroundSrcRect: SketchRect(100, 100, 1200, 900),
      ),
    );
    final spec = SketchExportPolicy.forDocument(cropped);
    expect(spec.format, SketchExportFormat.jpeg);
    expect(spec.width, 1200);
    expect(spec.height, 900);

    final croppedHuge = SketchDocument(
      paper: const SketchPaper(
        width: 800,
        height: 600,
        backgroundPath: '/tmp/b.jpg',
        backgroundPixelWidth: 4000,
        backgroundPixelHeight: 3000,
        backgroundSrcRect: SketchRect(0, 0, 3000, 1500),
      ),
    );
    final hugeSpec = SketchExportPolicy.forDocument(croppedHuge);
    expect(hugeSpec.format, SketchExportFormat.jpeg);
    expect(hugeSpec.width, 2048);
    expect(hugeSpec.height, 1024);

    expect(
      SketchExportPolicy.cropAspectRatio(
        SketchCropRatio.free,
        originalAspectRatio: 4 / 3,
      ),
      isNull,
    );
    expect(
      SketchExportPolicy.cropAspectRatio(
        SketchCropRatio.original,
        originalAspectRatio: 4 / 3,
      ),
      closeTo(4 / 3, 1e-9),
    );
  });
}
