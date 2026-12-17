import 'package:flutter_test/flutter_test.dart';
import 'package:OmniChat/core/services/sketch/sketch_document.dart';
import 'package:OmniChat/core/services/sketch/sketch_export_policy.dart';
import 'package:OmniChat/features/sketch/controllers/sketch_editor_controller.dart';
import 'package:OmniChat/features/sketch/models/sketch_tool.dart';

SketchEditorController _makeController({
  double width = 1000,
  double height = 1000,
}) {
  return SketchEditorController(
    paper: SketchPaper(width: width, height: height),
  );
}

SketchStroke _stroke(String id, List<SketchPoint> points, {double width = 6}) {
  return SketchStroke(
    id: id,
    brush: SketchBrushKind.pen,
    color: 0xFF000000,
    width: width,
    points: points,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SketchDocument / controller', () {
    test('stroke, erase and text commit in order', () {
      final c = _makeController();
      c.commitStroke(
        brush: SketchBrushKind.pen,
        color: 0xFF000000,
        width: 6,
        eraser: false,
        points: const [SketchPoint(10, 10), SketchPoint(100, 10)],
      );
      c.commitStroke(
        brush: SketchBrushKind.pen,
        color: 0xFF000000,
        width: 6,
        eraser: true,
        points: const [SketchPoint(20, 10), SketchPoint(30, 10)],
      );
      final id = c.addText(text: 'hello', x: 50, y: 50);
      expect(id, isNotNull);
      final elements = c.document.elements;
      expect(elements.length, 3);
      expect(elements[0], isA<StrokeElement>());
      expect(elements[1], isA<EraseElement>());
      expect(elements[2], isA<TextElement>());
      final text = (elements[2] as TextElement).text;
      expect(text.text, 'hello');
      expect(text.bounds.width, greaterThan(0));
      expect(text.bounds.height, greaterThan(0));
      expect(c.document.hasDrawnContent, isTrue);
      expect(c.canInsert, isTrue);
    });

    test('undo and redo restore snapshots', () {
      final c = _makeController();
      expect(c.canUndo, isFalse);
      c.commitStroke(
        brush: SketchBrushKind.marker,
        color: 0xFFE53935,
        width: 6,
        eraser: false,
        points: const [SketchPoint(0, 0), SketchPoint(50, 0)],
      );
      expect(c.document.elements.length, 1);
      c.undo();
      expect(c.document.elements, isEmpty);
      expect(c.canRedo, isTrue);
      c.redo();
      expect(c.document.elements.length, 1);
      expect(c.canRedo, isFalse);
    });

    test('clear is undoable', () {
      final c = _makeController();
      c.commitStroke(
        brush: SketchBrushKind.pen,
        color: 0xFF000000,
        width: 6,
        eraser: false,
        points: const [SketchPoint(0, 0), SketchPoint(50, 0)],
      );
      c.clear();
      expect(c.document.elements, isEmpty);
      expect(c.hasDrawnContent, isFalse);
      c.undo();
      expect(c.document.elements.length, 1);
      expect(c.hasDrawnContent, isTrue);
    });

    test('canvas limits block new elements after 1000 elements', () {
      final c = _makeController();
      final elements = List<SketchElement>.generate(
        999,
        (i) => StrokeElement(_stroke('s$i', const [SketchPoint(0, 0)])),
      );
      c.commit(SketchDocument(paper: c.paper, elements: elements, revision: 1));
      expect(c.canStartNewElement, isTrue);
      c.commitStroke(
        brush: SketchBrushKind.pen,
        color: 0xFF000000,
        width: 6,
        eraser: false,
        points: const [SketchPoint(5, 5), SketchPoint(15, 5)],
      );
      expect(c.document.elements.length, 1000);
      expect(c.isCanvasFull, isTrue);
      expect(c.canStartNewElement, isFalse);
    });

    test('document point limit blocks new elements', () {
      final c = _makeController();
      final points = List<SketchPoint>.generate(
        SketchLimits.maxDocumentPoints,
        (i) => const SketchPoint(0, 0),
      );
      c.commit(
        SketchDocument(
          paper: c.paper,
          elements: [StrokeElement(_stroke('big', points))],
          revision: 1,
        ),
      );
      expect(c.canStartNewElement, isFalse);
    });

    test('history keeps at most 100 entries', () {
      final c = _makeController();
      for (var i = 0; i < 130; i++) {
        final next = SketchDocument(
          paper: c.paper,
          elements: c.document.elements,
          revision: c.document.revision + 1,
        );
        c.commit(next);
      }
      var undone = 0;
      while (c.canUndo) {
        c.undo();
        undone++;
      }
      expect(undone, SketchLimits.maxUndoEntries);
    });

    test('history stays within the 300k retained-point budget', () {
      final c = _makeController();
      final points = List<SketchPoint>.generate(
        20000,
        (i) => SketchPoint(i.toDouble() % 500, 0),
      );
      var maxSeen = 0;
      for (var i = 0; i < 7; i++) {
        final current = c.document.elements.toList()
          ..add(StrokeElement(_stroke('s$i', points)));
        c.commit(
          SketchDocument(
            paper: c.paper,
            elements: current,
            revision: c.document.revision + 1,
          ),
        );
        expect(
          c.retainedPointCount,
          lessThanOrEqualTo(SketchLimits.maxRetainedHistoryPoints),
        );
        if (c.retainedPointCount > maxSeen) maxSeen = c.retainedPointCount;
      }
      expect(maxSeen, greaterThan(0));
      var undone = 0;
      while (c.canUndo) {
        c.undo();
        undone++;
      }
      expect(undone, lessThan(7));
    });

    test('transform commits new ids and keeps selection valid', () {
      final c = _makeController();
      c.commitStroke(
        brush: SketchBrushKind.pen,
        color: 0xFF000000,
        width: 6,
        eraser: false,
        points: const [SketchPoint(10, 10), SketchPoint(100, 10)],
      );
      final original = c.document.elements.single;
      expect(c.selectElementAt(50, 10.5), isTrue);
      expect(c.selectedIds, {original.id});
      expect(c.beginTransform(), isTrue);
      c.updateTransform(scale: 2.0, dx: 10, dy: 5);
      expect(c.selectionBounds, isNotNull);
      c.commitTransform();
      final transformed = c.document.elements.single;
      expect(transformed.id, isNot(original.id));
      expect(c.selectedIds, {transformed.id});
      expect(c.document.elementById(original.id), isNull);
      final stroke = (transformed as StrokeElement).stroke;
      expect(stroke.width, closeTo(12, 1e-9));
      final first = stroke.points.first;
      expect(first.x, closeTo(30, 1e-9));
      expect(first.y, closeTo(25, 1e-9));
    });

    test('transform scales around the given pivot', () {
      final c = _makeController();
      c.commitStroke(
        brush: SketchBrushKind.pen,
        color: 0xFF000000,
        width: 6,
        eraser: false,
        points: const [SketchPoint(10, 10), SketchPoint(100, 10)],
      );
      expect(c.selectElementAt(50, 10.5), isTrue);
      final bounds = c.selectionBounds!;
      expect(bounds.left, closeTo(7, 1e-9));
      expect(bounds.top, closeTo(7, 1e-9));
      // Scale 2x around the top-left corner (7, 7).
      expect(c.beginTransform(pivotX: 7, pivotY: 7), isTrue);
      c.updateTransform(scale: 2.0);
      final preview = c.selectionBounds!;
      expect(preview.left, closeTo(7, 1e-9));
      expect(preview.top, closeTo(7, 1e-9));
      expect(preview.width, closeTo(192, 1e-9));
      expect(preview.height, closeTo(12, 1e-9));
      c.commitTransform();
      final stroke = (c.document.elements.single as StrokeElement).stroke;
      expect(stroke.width, closeTo(12, 1e-9));
      expect(stroke.points.first.x, closeTo(13, 1e-9));
      expect(stroke.points.first.y, closeTo(13, 1e-9));
    });

    test('new commit drops redo before trimming undo by point budget', () {
      final c = _makeController();
      final redoPoints = List<SketchPoint>.generate(
        120000,
        (i) => SketchPoint(i.toDouble() % 500, 0),
      );
      c.commit(
        SketchDocument(
          paper: c.paper,
          elements: [StrokeElement(_stroke('a', redoPoints))],
          revision: 1,
        ),
      );
      c.undo();
      expect(c.canRedo, isTrue);
      final nextPoints = List<SketchPoint>.generate(
        100000,
        (i) => SketchPoint(i.toDouble() % 500, 0),
      );
      c.commit(
        SketchDocument(
          paper: c.paper,
          elements: [StrokeElement(_stroke('b', nextPoints))],
          revision: 2,
        ),
      );
      // 100k current + 100k undo = 200k <= 300k; the old 120k redo entry
      // must not count against the budget because commit clears it.
      expect(c.canRedo, isFalse);
      expect(c.canUndo, isTrue);
      expect(
        c.retainedPointCount,
        lessThanOrEqualTo(SketchLimits.maxRetainedHistoryPoints),
      );
    });

    test('deleteSelection removes selected elements and is undoable', () {
      final c = _makeController();
      c.commitStroke(
        brush: SketchBrushKind.pen,
        color: 0xFF000000,
        width: 6,
        eraser: false,
        points: const [SketchPoint(10, 10), SketchPoint(100, 10)],
      );
      expect(c.selectElementAt(50, 10.5), isTrue);
      c.deleteSelection();
      expect(c.document.elements, isEmpty);
      expect(c.hasSelection, isFalse);
      c.undo();
      expect(c.document.elements.length, 1);
    });

    test('replacePaper clears elements and history', () {
      final c = _makeController();
      c.commitStroke(
        brush: SketchBrushKind.pen,
        color: 0xFF000000,
        width: 6,
        eraser: false,
        points: const [SketchPoint(0, 0), SketchPoint(30, 0)],
      );
      c.replacePaper(paper: const SketchPaper(width: 800, height: 600));
      expect(c.document.elements, isEmpty);
      expect(c.canUndo, isFalse);
      expect(c.paper.width, 800);
    });

    test('tool switching clears selection; undo requires further step', () {
      final c = _makeController();
      c.commitStroke(
        brush: SketchBrushKind.pen,
        color: 0xFF000000,
        width: 6,
        eraser: false,
        points: const [SketchPoint(10, 10), SketchPoint(100, 10)],
      );
      c.selectElementAt(50, 10.5);
      expect(c.hasSelection, isTrue);
      c.setTool(c.tool == SketchTool.pen ? SketchTool.eraser : SketchTool.pen);
      expect(c.hasSelection, isFalse);
      c.undo();
      expect(c.hasSelection, isFalse);
    });

    test('updateText edits in place and empty text removes it', () {
      final c = _makeController();
      final id = c.addText(text: 'Hello', x: 100, y: 100, fontSize: 20);
      expect(id, isNotNull);
      final before = (c.document.elements.single as TextElement).text;
      expect(c.textElementAt(105, 105)?.id, id);
      expect(c.updateText(id: id!, text: 'Updated'), id);
      final after = (c.document.elements.single as TextElement).text;
      expect(after.id, before.id);
      expect(after.text, 'Updated');
      expect(after.x, before.x);
      expect(after.y, before.y);
      expect(after.fontSize, before.fontSize);
      expect(after.color, before.color);
      expect(after.bounds.width, greaterThan(before.bounds.width));
      c.undo();
      expect((c.document.elements.single as TextElement).text.text, 'Hello');
      c.redo();
      expect((c.document.elements.single as TextElement).text.text, 'Updated');
      expect(c.updateText(id: id, text: '   '), isNull);
      expect(c.document.elements, isEmpty);
      c.undo();
      expect(c.document.elements.length, 1);
    });

    test('addText is blocked when the canvas is full', () {
      final c = _makeController();
      final elements = List<SketchElement>.generate(
        SketchLimits.maxElements,
        (i) => StrokeElement(_stroke('s$i', const [SketchPoint(0, 0)])),
      );
      c.commit(SketchDocument(paper: c.paper, elements: elements, revision: 1));
      expect(c.isCanvasFull, isTrue);
      expect(c.addText(text: 'late', x: 10, y: 10), isNull);
      expect(c.document.elements.length, SketchLimits.maxElements);
    });

    test('canInsert requires visible content even with a background paper', () {
      final c = SketchEditorController(
        paper: const SketchPaper(
          width: 100,
          height: 80,
          backgroundPath: 'bg.png',
          backgroundPixelWidth: 100,
          backgroundPixelHeight: 80,
        ),
      );
      expect(c.canInsert, isFalse);
      c.commitStroke(
        brush: SketchBrushKind.pen,
        color: 0xFF000000,
        width: 6,
        eraser: false,
        points: const [SketchPoint(10, 10), SketchPoint(60, 10)],
      );
      expect(c.canInsert, isTrue);
    });

    test(
      'crop is disabled on blank paper and undoable on background paper',
      () {
        final blank = _makeController();
        expect(blank.canCrop, isFalse);
        blank.enterCropMode();
        expect(blank.isCropping, isFalse);

        final c = SketchEditorController(
          paper: const SketchPaper(
            width: 400,
            height: 300,
            backgroundPath: 'bg.png',
            backgroundPixelWidth: 800,
            backgroundPixelHeight: 600,
          ),
        );
        addTearDown(c.dispose);
        expect(c.canCrop, isTrue);
        expect(c.canInsert, isFalse);

        c.commitStroke(
          brush: SketchBrushKind.pen,
          color: 0xFF000000,
          width: 6,
          eraser: false,
          points: const [SketchPoint(120, 100), SketchPoint(200, 160)],
        );
        c.commitStroke(
          brush: SketchBrushKind.pen,
          color: 0xFF000000,
          width: 6,
          eraser: false,
          points: const [SketchPoint(10, 10), SketchPoint(20, 20)],
        );
        c.addText(text: 'Keep', x: 150, y: 120, fontSize: 20, maxWidth: 100);

        // Full-paper crop is a no-op and adds no undo entry.
        c.enterCropMode();
        expect(c.isCropping, isTrue);
        expect(c.applyCrop(), isFalse);
        expect(c.isCropping, isFalse);
        expect(c.document.elements.length, 3);

        c.enterCropMode();
        c.setCropRatio(SketchCropRatio.square);
        expect(c.cropRect!.width, closeTo(c.cropRect!.height, 1e-6));
        c.updateCropRect(const SketchRect(100, 50, 200, 200));
        expect(c.cropPreviewPixels, (width: 400, height: 400));
        expect(c.applyCrop(), isTrue);

        expect(c.isCropping, isFalse);
        expect(c.isCropped, isTrue);
        expect(c.paper.width, 200);
        expect(c.paper.height, 200);
        expect(c.paper.backgroundSrcRect, const SketchRect(200, 100, 400, 400));
        // Stroke at (10..20, 10..20) was outside the crop rect and pruned.
        expect(c.document.elements.length, 2);
        final shiftedStroke =
            (c.document.elements.first as StrokeElement).stroke;
        expect(shiftedStroke.points.first.x, closeTo(20, 1e-6));
        expect(shiftedStroke.points.first.y, closeTo(50, 1e-6));
        final shiftedText = (c.document.elements.last as TextElement).text;
        expect(shiftedText.x, closeTo(50, 1e-6));
        expect(shiftedText.y, closeTo(70, 1e-6));
        expect(shiftedText.bounds.left, closeTo(50, 1e-6));
        expect(shiftedText.bounds.top, closeTo(70, 1e-6));

        // Sequential crop composes against the current backgroundSrcRect.
        c.enterCropMode();
        c.updateCropRect(const SketchRect(50, 25, 100, 100));
        expect(c.applyCrop(), isTrue);
        expect(c.paper.backgroundSrcRect, const SketchRect(300, 150, 200, 200));

        // Undo restores both crops cleanly.
        c.undo();
        expect(c.paper.backgroundSrcRect, const SketchRect(200, 100, 400, 400));
        c.undo();
        expect(c.isCropped, isFalse);
        expect(c.paper.width, 400);
        expect(c.document.elements.length, 3);
        c.redo();
        expect(c.isCropped, isTrue);
        expect(c.paper.backgroundSrcRect, const SketchRect(200, 100, 400, 400));
      },
    );

    test('cropping alone without strokes enables canInsert', () {
      final c = SketchEditorController(
        paper: const SketchPaper(
          width: 400,
          height: 300,
          backgroundPath: 'bg.png',
          backgroundPixelWidth: 400,
          backgroundPixelHeight: 300,
        ),
      );
      addTearDown(c.dispose);
      expect(c.canInsert, isFalse);
      c.enterCropMode();
      c.updateCropRect(const SketchRect(40, 30, 200, 150));
      expect(c.applyCrop(), isTrue);
      expect(c.hasDrawnContent, isFalse);
      expect(c.hasChanges, isTrue);
      expect(c.canInsert, isTrue);
      c.undo();
      expect(c.canInsert, isFalse);
    });

    test(
      'canCrop requires valid pixel bounds and locked update preserves aspect',
      () {
        final invalid = SketchEditorController(
          paper: const SketchPaper(
            width: 40,
            height: 400,
            backgroundPath: 'bg.png',
          ),
        );
        addTearDown(invalid.dispose);
        expect(invalid.canCrop, isFalse);

        final narrow = SketchEditorController(
          paper: const SketchPaper(
            width: 40,
            height: 400,
            backgroundPath: 'bg.png',
            backgroundPixelWidth: 40,
            backgroundPixelHeight: 400,
          ),
        );
        addTearDown(narrow.dispose);
        expect(narrow.canCrop, isTrue);
        narrow.enterCropMode();
        narrow.setCropRatio(SketchCropRatio.wide16x9);
        final fitted = narrow.cropRect!;
        expect(fitted.width / fitted.height, closeTo(16 / 9, 1e-6));
        // Moving/updating the locked rect preserves the 16:9 height (< minCropSize).
        narrow.updateCropRect(
          SketchRect(fitted.left, fitted.top + 20, fitted.width, fitted.height),
        );
        expect(
          narrow.cropRect!.width / narrow.cropRect!.height,
          closeTo(16 / 9, 1e-6),
        );
      },
    );
  });
}
