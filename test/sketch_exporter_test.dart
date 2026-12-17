import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:OmniChat/core/services/sketch/sketch_document.dart';
import 'package:OmniChat/features/sketch/painters/sketch_scene_renderer.dart';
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

  testWidgets('active eraser clears ink immediately in preview paint', (
    tester,
  ) async {
    final doc = SketchDocument(
      paper: const SketchPaper(width: 100, height: 100),
      elements: const [
        StrokeElement(
          SketchStroke(
            id: 's',
            brush: SketchBrushKind.marker,
            color: 0xFF000000,
            width: 30,
            points: [SketchPoint(10, 50), SketchPoint(90, 50)],
          ),
        ),
      ],
    );
    const activeEraser = SketchStroke(
      id: 'active',
      brush: SketchBrushKind.pen,
      color: 0xFF000000,
      width: 3,
      points: [SketchPoint(50, 20), SketchPoint(50, 80)],
    );
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder, ui.Rect.fromLTWH(0, 0, 100, 100));
    paintSketchScene(canvas, doc, null, activeEraser: activeEraser);
    final picture = recorder.endRecording();
    final image = await tester.runAsync(() => picture.toImage(100, 100));
    expect(image, isNotNull);
    final data = await tester.runAsync(
      () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
    );
    expect(data, isNotNull);
    final pixels = data!.buffer.asUint8List();
    int red(int x, int y) => pixels[(y * 100 + x) * 4];
    expect(red(20, 50), 0);
    expect(red(50, 50), 255);
    image!.dispose();
    picture.dispose();
  });

  testWidgets('highlighter exports at 4x width with 0.4 opacity', (
    tester,
  ) async {
    final doc = SketchDocument(
      paper: const SketchPaper(width: 200, height: 200),
      elements: const [
        StrokeElement(
          SketchStroke(
            id: 'h1',
            brush: SketchBrushKind.highlighter,
            color: 0xFFFF0000,
            width: 5,
            points: [SketchPoint(20, 100), SketchPoint(180, 100)],
          ),
        ),
      ],
    );
    final result = await tester.runAsync(
      () => SketchExporter.export(doc, null),
    );
    expect(result, isNotNull);
    final decoded = img.decodePng(result!.bytes)!;
    // Paper 200 -> 1536 output (scale 7.68). Center line y=768, half width
    // 5 * 4 / 2 * 7.68 = 76.8 px; pen width would only cover ~19 px.
    final onLine = decoded.getPixel(768, 768);
    expect(onLine.r, 255);
    expect(onLine.g, inInclusiveRange(140, 170));
    expect(onLine.b, inInclusiveRange(140, 170));
    final wide = decoded.getPixel(768, 768 + 60);
    expect(wide.g, inInclusiveRange(140, 170));
    final outside = decoded.getPixel(768, 768 + 90);
    expect(outside.g, 255);
    expect(outside.b, 255);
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

  testWidgets(
    'cropped background exports only cropped region and shifted ink',
    (tester) async {
      // 80x40 image: left half red, right half blue.
      final src = img.Image(width: 80, height: 40);
      img.fill(src, color: img.ColorRgb8(220, 20, 20));
      img.fillRect(
        src,
        x1: 40,
        y1: 0,
        x2: 79,
        y2: 39,
        color: img.ColorRgb8(20, 20, 220),
      );
      final srcPng = Uint8List.fromList(img.encodePng(src));
      final bg = (await tester.runAsync(
        () => SketchBackgroundLoader.decodeBytes(srcPng),
      ))!;
      addTearDown(bg.dispose);

      // Cropped to the right (blue) half: 40x40 starting at x=40.
      final doc = SketchDocument(
        paper: SketchPaper(
          width: 40,
          height: 40,
          backgroundPath: 'bg.png',
          backgroundPixelWidth: bg.width,
          backgroundPixelHeight: bg.height,
          backgroundSrcRect: const SketchRect(40, 0, 40, 40),
        ),
        elements: const [
          StrokeElement(
            SketchStroke(
              id: 's1',
              brush: SketchBrushKind.marker,
              color: 0xFFFFFFFF,
              width: 8,
              points: [SketchPoint(10, 20), SketchPoint(30, 20)],
            ),
          ),
        ],
      );
      final result = await tester.runAsync(
        () => SketchExporter.export(doc, bg),
      );
      expect(result, isNotNull);
      final decoded = img.decodeJpg(result!.bytes)!;
      expect(decoded.width, 40);
      expect(decoded.height, 40);
      final bgPx = decoded.getPixel(5, 5);
      expect(bgPx.b, greaterThan(150));
      expect(bgPx.r, lessThan(80));
      final inkPx = decoded.getPixel(20, 20);
      expect(inkPx.r, greaterThan(180));
      expect(inkPx.g, greaterThan(180));
      expect(inkPx.b, greaterThan(180));
    },
  );

  testWidgets('overlapping calligraphy stroke has no white winding holes', (
    tester,
  ) async {
    // Tight 180-degree hairpin / self-overlap on thick calligraphy brush.
    // Paper 200x200 exports at 1536x1536 (scale 7.68).
    final doc = SketchDocument(
      paper: const SketchPaper(width: 200, height: 200),
      elements: const [
        StrokeElement(
          SketchStroke(
            id: 'c1',
            brush: SketchBrushKind.calligraphy,
            color: 0xFF000000,
            width: 14,
            points: [
              SketchPoint(40, 100),
              SketchPoint(120, 100),
              SketchPoint(120, 102),
              SketchPoint(40, 102),
            ],
          ),
        ),
      ],
    );
    final result = await tester.runAsync(
      () => SketchExporter.export(doc, null),
    );
    expect(result, isNotNull);
    final decoded = img.decodePng(result!.bytes)!;
    // Check pixels all along the overlapping centerline (y=776 in 1536 space).
    for (final x in [450, 600, 750, 880]) {
      final px = decoded.getPixel(x, 776);
      expect(px.r, lessThan(40), reason: 'white hole at x=$x');
      expect(px.g, lessThan(40), reason: 'white hole at x=$x');
      expect(px.b, lessThan(40), reason: 'white hole at x=$x');
    }

    // Self-crossing calligraphy X stroke at crossing center (100,100 -> 768,768).
    final crossDoc = SketchDocument(
      paper: const SketchPaper(width: 200, height: 200),
      elements: const [
        StrokeElement(
          SketchStroke(
            id: 'c2',
            brush: SketchBrushKind.calligraphy,
            color: 0xFF000000,
            width: 14,
            points: [
              SketchPoint(50, 50),
              SketchPoint(150, 150),
              SketchPoint(150, 50),
              SketchPoint(50, 150),
            ],
          ),
        ),
      ],
    );
    final crossResult = await tester.runAsync(
      () => SketchExporter.export(crossDoc, null),
    );
    final crossDecoded = img.decodePng(crossResult!.bytes)!;
    final crossCenter = crossDecoded.getPixel(768, 768);
    expect(crossCenter.r, lessThan(40));
    expect(crossCenter.g, lessThan(40));
    expect(crossCenter.b, lessThan(40));

    // Overlapping pen hairpin has no white winding holes along centerline.
    final penDoc = SketchDocument(
      paper: const SketchPaper(width: 200, height: 200),
      elements: const [
        StrokeElement(
          SketchStroke(
            id: 'p1',
            brush: SketchBrushKind.pen,
            color: 0xFF000000,
            width: 14,
            points: [
              SketchPoint(40, 100),
              SketchPoint(120, 100),
              SketchPoint(120, 102),
              SketchPoint(40, 102),
            ],
          ),
        ),
      ],
    );
    final penResult = await tester.runAsync(
      () => SketchExporter.export(penDoc, null),
    );
    final penDecoded = img.decodePng(penResult!.bytes)!;
    for (final x in [450, 600, 750, 880]) {
      final px = penDecoded.getPixel(x, 776);
      expect(px.r, lessThan(40), reason: 'pen white hole at x=$x');
      expect(px.g, lessThan(40), reason: 'pen white hole at x=$x');
      expect(px.b, lessThan(40), reason: 'pen white hole at x=$x');
    }
  });

  testWidgets(
    '45-degree flat pen stroke stays continuous and overlapping flat stroke has no white holes',
    (tester) async {
      final diagDoc = SketchDocument(
        paper: const SketchPaper(width: 200, height: 200),
        elements: const [
          StrokeElement(
            SketchStroke(
              id: 'f1',
              brush: SketchBrushKind.flat,
              color: 0xFF000000,
              width: 10,
              points: [SketchPoint(40, 40), SketchPoint(160, 160)],
            ),
          ),
        ],
      );
      final diagResult = await tester.runAsync(
        () => SketchExporter.export(diagDoc, null),
      );
      final diagDecoded = img.decodePng(diagResult!.bytes)!;
      final mid = diagDecoded.getPixel(768, 768);
      expect(mid.r, lessThan(40));
      expect(mid.g, lessThan(40));
      expect(mid.b, lessThan(40));

      final hairpinDoc = SketchDocument(
        paper: const SketchPaper(width: 200, height: 200),
        elements: const [
          StrokeElement(
            SketchStroke(
              id: 'f2',
              brush: SketchBrushKind.flat,
              color: 0xFF000000,
              width: 10,
              points: [
                SketchPoint(40, 100),
                SketchPoint(120, 100),
                SketchPoint(120, 102),
                SketchPoint(40, 102),
              ],
            ),
          ),
        ],
      );
      final hairpinResult = await tester.runAsync(
        () => SketchExporter.export(hairpinDoc, null),
      );
      final hairpinDecoded = img.decodePng(hairpinResult!.bytes)!;
      for (final x in [450, 600, 750, 880]) {
        final px = hairpinDecoded.getPixel(x, 776);
        expect(px.r, lessThan(40), reason: 'flat white hole at x=$x');
        expect(px.g, lessThan(40), reason: 'flat white hole at x=$x');
        expect(px.b, lessThan(40), reason: 'flat white hole at x=$x');
      }
    },
  );

  testWidgets('marker renders noticeably wider than pen at the same width', (
    tester,
  ) async {
    Future<int> strokeSpan(SketchBrushKind brush) async {
      final doc = SketchDocument(
        paper: const SketchPaper(width: 200, height: 200),
        elements: [
          StrokeElement(
            SketchStroke(
              id: 's',
              brush: brush,
              color: 0xFF000000,
              width: 10,
              points: const [SketchPoint(40, 100), SketchPoint(160, 100)],
            ),
          ),
        ],
      );
      final result = await tester.runAsync(
        () => SketchExporter.export(doc, null),
      );
      final decoded = img.decodePng(result!.bytes)!;
      var darkRows = 0;
      for (var y = 600; y < 936; y++) {
        if (decoded.getPixel(768, y).r < 128) darkRows++;
      }
      return darkRows;
    }

    final penRows = await strokeSpan(SketchBrushKind.pen);
    final markerRows = await strokeSpan(SketchBrushKind.marker);
    expect(markerRows, greaterThan((penRows * 1.4).round()));
  });
}
