import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:OmniChat/core/services/sketch/sketch_document.dart';
import 'package:OmniChat/features/sketch/services/sketch_exporter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('blank document exports PNG at 1536 long side', (tester) async {
    final doc = SketchDocument(
      paper: const SketchPaper(width: 1536, height: 1024),
      elements: const [
        StrokeElement(
          SketchStroke(
            id: 's1',
            brush: SketchBrushKind.pen,
            color: 0xFF000000,
            width: 12,
            points: [SketchPoint(100, 100), SketchPoint(400, 300)],
          ),
        ),
      ],
    );
    final result = await tester.runAsync(
      () => SketchExporter.export(doc, null),
    );
    expect(result, isNotNull);
    expect(result!.ext, 'png');
    expect(result.mime, 'image/png');
    expect(result.bytes.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
    final decoded = img.decodePng(result.bytes)!;
    expect(decoded.width, 1536);
    expect(decoded.height, 1024);
    // Paper corner is white; the stroke pixel is dark.
    final corner = decoded.getPixel(4, 4);
    expect(corner.r, 255);
    expect(corner.g, 255);
    expect(corner.b, 255);
    final strokePx = decoded.getPixel(300, 240);
    expect(strokePx.r < 80 && strokePx.g < 80 && strokePx.b < 80, isTrue);
  });

  testWidgets('photo background exports JPEG and eraser cannot erase it', (
    tester,
  ) async {
    final src = img.Image(width: 64, height: 48);
    img.fill(src, color: img.ColorRgb8(200, 30, 30));
    final srcPng = Uint8List.fromList(img.encodePng(src));
    final bg = await tester.runAsync(
      () => SketchBackgroundLoader.decodeBytes(srcPng),
    );
    expect(bg, isNotNull);
    expect(bg!.width, 64);
    expect(bg.height, 48);
    addTearDown(bg.dispose);

    final doc = SketchDocument(
      paper: SketchPaper(
        width: 64,
        height: 48,
        backgroundPath: 'bg.png',
        backgroundPixelWidth: 64,
        backgroundPixelHeight: 48,
      ),
      elements: const [
        // Vertical ink line at x = 10.
        StrokeElement(
          SketchStroke(
            id: 'ink',
            brush: SketchBrushKind.pen,
            color: 0xFF000000,
            width: 10,
            points: [SketchPoint(10, 5), SketchPoint(10, 40)],
          ),
        ),
        // Horizontal eraser crossing the line at y = 20. Width 3 * 4 = 12.
        EraseElement(
          SketchStroke(
            id: 'erase',
            brush: SketchBrushKind.pen,
            color: 0xFF000000,
            width: 3,
            points: [SketchPoint(5, 20), SketchPoint(30, 20)],
          ),
        ),
      ],
    );
    final result = await tester.runAsync(() => SketchExporter.export(doc, bg));
    expect(result, isNotNull);
    expect(result!.ext, 'jpg');
    expect(result.mime, 'image/jpeg');
    expect(result.bytes[0], 0xFF);
    expect(result.bytes[1], 0xD8);
    final decoded = img.decodeJpg(result.bytes)!;
    expect(decoded.width, 64);
    expect(decoded.height, 48);
    // Ink above the eraser stays dark.
    final inkPx = decoded.getPixel(10, 8);
    expect(inkPx.r < 90 && inkPx.g < 90 && inkPx.b < 90, isTrue);
    // The eraser removed ink but exposed the red background, not white paper.
    final erasedPx = decoded.getPixel(10, 20);
    expect(erasedPx.r > 150, isTrue);
    expect(erasedPx.g < 90, isTrue);
    expect(erasedPx.b < 90, isTrue);
    // Untouched background stays red.
    final bgPx = decoded.getPixel(50, 40);
    expect(bgPx.r > 150, isTrue);
    expect(bgPx.g < 90, isTrue);
    expect(bgPx.b < 90, isTrue);
  });

  testWidgets('background loader rejects oversized and invalid bytes', (
    tester,
  ) async {
    Future<String?> errorCode(Uint8List bytes) async {
      try {
        await SketchBackgroundLoader.decodeBytes(bytes);
        return null;
      } on SketchBackgroundException catch (e) {
        return e.code;
      }
    }

    final oversized = Uint8List(SketchBackgroundLoader.maxSourceBytes + 1);
    expect(
      await tester.runAsync(() => errorCode(oversized)),
      'sketchBackgroundTooLarge',
    );
    expect(
      await tester.runAsync(() => errorCode(Uint8List.fromList([1, 2, 3, 4]))),
      'sketchBackgroundDecodeFailed',
    );
  });

  testWidgets(
    'EXIF-rotated photo decodes orientation-aware and stays undistorted',
    (tester) async {
      // 2400x1600: left half red, right half blue; EXIF orientation 6 rotates
      // the displayed image 90° CW to 1600x2400.
      final src = img.Image(width: 2400, height: 1600);
      img.fill(src, color: img.ColorRgb8(255, 0, 0));
      img.fillRect(
        src,
        x1: 1200,
        y1: 0,
        x2: 2399,
        y2: 1599,
        color: img.ColorRgb8(0, 0, 255),
      );
      src.exif.imageIfd.orientation = 6;
      final bytes = Uint8List.fromList(img.encodeJpg(src, quality: 90));

      final decoded = await tester.runAsync(
        () => SketchBackgroundLoader.decodeBytes(bytes),
      );
      expect(decoded, isNotNull);
      // Long side capped at 2048 in the displayed (rotated) orientation.
      expect(decoded!.width, 1365);
      expect(decoded.height, 2048);

      final rgba = await tester.runAsync(
        () => decoded.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      final pixels = rgba!.buffer.asUint8List();
      int idx(int x, int y) => (y * decoded.width + x) * 4;
      // After the 90° CW rotation the original left (red) half is on top.
      final top = idx(decoded.width ~/ 2, decoded.height ~/ 8);
      expect(pixels[top], greaterThan(150));
      expect(pixels[top + 2], lessThan(100));
      final bottom = idx(
        decoded.width ~/ 2,
        decoded.height - decoded.height ~/ 8,
      );
      expect(pixels[bottom], lessThan(100));
      expect(pixels[bottom + 2], greaterThan(150));
      decoded.dispose();
    },
  );
}
