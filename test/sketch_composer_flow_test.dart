import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/providers/assistant_provider.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/sketch/sketch_export_policy.dart';
import 'package:OmniChat/features/home/widgets/chat_input_bar.dart';
import 'package:OmniChat/features/sketch/models/sketch_request.dart';
import 'package:OmniChat/features/sketch/services/sketch_exporter.dart';
import 'package:OmniChat/features/sketch/services/sketch_flow.dart';
import 'package:OmniChat/features/sketch/widgets/sketch_canvas.dart';
import 'package:OmniChat/features/sketch/widgets/sketch_editor_page.dart';
import 'package:OmniChat/l10n/app_localizations.dart';
import 'package:OmniChat/shared/widgets/snackbar.dart';

final List<int> _pngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
);

File writePng(Directory dir, String name) {
  final file = File('${dir.path}${Platform.pathSeparator}$name');
  file.writeAsBytesSync(_pngBytes);
  return file;
}

File writeImagePng(
  Directory dir,
  String name, {
  int width = 160,
  int height = 120,
}) {
  final file = File('${dir.path}${Platform.pathSeparator}$name');
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(235, 235, 235));
  file.writeAsBytesSync(img.encodePng(image));
  return file;
}

Widget wrapApp(Widget child) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => SettingsProvider()),
      ChangeNotifierProvider(create: (_) => AssistantProvider()),
    ],
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );
}

Future<void> drawStroke(WidgetTester tester) async {
  final center = tester.getCenter(find.byType(SketchCanvas));
  final gesture = await tester.startGesture(center - const Offset(40, 0));
  await gesture.moveBy(const Offset(20, 0));
  await gesture.moveBy(const Offset(20, 0));
  await gesture.moveBy(const Offset(20, 0));
  await gesture.up();
  await tester.pump();
}

class _SketchHost extends StatefulWidget {
  const _SketchHost({required this.mediaController, required this.saveHandler});

  final ChatInputBarController mediaController;
  final SketchSaveHandler saveHandler;

  @override
  State<_SketchHost> createState() => _SketchHostState();
}

/// Mirrors HomePageController.onAnnotateImage: open the sketch editor with
/// the tapped image as the background and replace that slot on confirm.
class _AnnotateHost extends StatefulWidget {
  const _AnnotateHost({
    required this.mediaController,
    required this.saveHandler,
  });

  final ChatInputBarController mediaController;
  final SketchSaveHandler saveHandler;

  @override
  State<_AnnotateHost> createState() => _AnnotateHostState();
}

class _AnnotateHostState extends State<_AnnotateHost> {
  Future<void> _annotateImage(int index) async {
    final paths = widget.mediaController.imagePaths;
    if (index < 0 || index >= paths.length) return;
    final path = paths[index];
    final newPath = await SketchFlow.open(
      context,
      request: SketchRequest(backgroundPath: path),
      saveHandler: widget.saveHandler,
    );
    if (newPath == null || !mounted) return;
    widget.mediaController.replaceImageAt(index, newPath);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Expanded(child: SizedBox()),
        ChatInputBar(
          mediaController: widget.mediaController,
          onAnnotateImage: _annotateImage,
        ),
      ],
    );
  }
}

class _SketchHostState extends State<_SketchHost> {
  Future<void> _openSketch() async {
    final path = await SketchFlow.open(
      context,
      request: const SketchRequest(initialRatio: SketchPaperRatio.square),
      saveHandler: widget.saveHandler,
    );
    if (path != null && mounted) {
      widget.mediaController.addImages(<String>[path]);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: Center(
            child: TextButton(
              onPressed: _openSketch,
              child: const Text('open-sketch'),
            ),
          ),
        ),
        ChatInputBar(mediaController: widget.mediaController),
      ],
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tempDir = Directory.systemTemp.createTempSync('sketch_composer_test_');
  });

  tearDown(() {
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  testWidgets('addImages before bind lands as a pending attachment', (
    tester,
  ) async {
    final controller = ChatInputBarController();
    final file = writePng(tempDir, 'a.png');
    controller.addImages(<String>[file.path]);
    expect(controller.imagePaths, [file.path]);
    expect(() => controller.imagePaths.add('x'), throwsUnsupportedError);
    await tester.pumpWidget(wrapApp(ChatInputBar(mediaController: controller)));
    await tester.pump();
    expect(find.byType(Image), findsWidgets);
  });

  testWidgets('replaceImageAt swaps the same index and keeps the old file', (
    tester,
  ) async {
    final controller = ChatInputBarController();
    final oldFile = writePng(tempDir, 'old.png');
    final newFile = writePng(tempDir, 'new.png');
    final extra = writePng(tempDir, 'extra.png');
    controller.addImages(<String>[oldFile.path, extra.path]);
    await tester.pumpWidget(wrapApp(ChatInputBar(mediaController: controller)));
    await tester.pump();

    controller.replaceImageAt(0, newFile.path);
    await tester.pump();
    expect(controller.imagePaths, [newFile.path, extra.path]);
    expect(oldFile.existsSync(), isTrue);

    controller.replaceImageAt(5, newFile.path);
    controller.replaceImageAt(-1, newFile.path);
    await tester.pump();
    expect(controller.imagePaths, [newFile.path, extra.path]);
  });

  testWidgets(
    'tapping a thumbnail opens the editor on that image and replaces it on insert',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        final controller = ChatInputBarController();
        final first = writeImagePng(tempDir, 'first.png');
        final second = writeImagePng(tempDir, 'second.png');
        final replacement = writeImagePng(tempDir, 'annotated.png');
        controller.addImages(<String>[first.path, second.path]);
        String? editedBackgroundPath;
        await tester.pumpWidget(
          wrapApp(
            _AnnotateHost(
              mediaController: controller,
              saveHandler: (doc, bg) async {
                editedBackgroundPath = doc.paper.backgroundPath;
                return replacement.path;
              },
            ),
          ),
        );
        await tester.pump();
        expect(find.byTooltip('Draw on this image'), findsNWidgets(2));
        expect(find.bySemanticsLabel('Draw on this image'), findsNWidgets(2));
        expect(find.byType(BottomSheet), findsNothing);

        await tester.runAsync(() async {
          await tester.tap(find.byType(Image).at(1));
          await Future<void>.delayed(const Duration(milliseconds: 500));
        });
        await tester.pumpAndSettle();
        expect(find.byType(SketchEditorPage), findsOneWidget);
        expect(find.byType(BottomSheet), findsNothing);

        await drawStroke(tester);
        await tester.tap(find.byTooltip('Insert'));
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await Future<void>.delayed(Duration.zero);
        });
        await tester.pump();
        expect(find.byType(SketchEditorPage), findsNothing);
        expect(editedBackgroundPath, second.path);
        expect(controller.imagePaths, [first.path, replacement.path]);
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets('thumbnail without onAnnotateImage is inert without tooltip', (
    tester,
  ) async {
    final controller = ChatInputBarController();
    final file = writePng(tempDir, 'inert.png');
    controller.addImages(<String>[file.path]);
    await tester.pumpWidget(wrapApp(ChatInputBar(mediaController: controller)));
    await tester.pump();
    expect(find.byTooltip('Draw on this image'), findsNothing);
    await tester.tap(find.byType(Image).first);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(SketchEditorPage), findsNothing);
    expect(controller.imagePaths, [file.path]);
  });

  testWidgets('sketch flow inserts the saved path into the composer', (
    tester,
  ) async {
    final controller = ChatInputBarController();
    final saved = writePng(tempDir, 'sketch_result.png');
    await tester.pumpWidget(
      wrapApp(
        _SketchHost(
          mediaController: controller,
          saveHandler: (doc, bg) async => saved.path,
        ),
      ),
    );
    await tester.tap(find.text('open-sketch'));
    await tester.pumpAndSettle();
    expect(find.byType(SketchEditorPage), findsOneWidget);
    await drawStroke(tester);
    await tester.tap(find.byTooltip('Insert'));
    await tester.pumpAndSettle();
    expect(find.byType(SketchEditorPage), findsNothing);
    expect(controller.imagePaths, [saved.path]);
    expect(find.byType(Image), findsWidgets);
  });

  testWidgets('cancelling the sketch flow does not add an image', (
    tester,
  ) async {
    final controller = ChatInputBarController();
    await tester.pumpWidget(
      wrapApp(
        _SketchHost(
          mediaController: controller,
          saveHandler: (doc, bg) async => '/tmp/never_used.png',
        ),
      ),
    );
    await tester.tap(find.text('open-sketch'));
    await tester.pumpAndSettle();
    expect(find.byType(SketchEditorPage), findsOneWidget);
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(SketchEditorPage), findsNothing);
    expect(controller.imagePaths, isEmpty);
  });

  testWidgets('export failure shows a snackbar and keeps the editor open', (
    tester,
  ) async {
    final controller = ChatInputBarController();
    await tester.pumpWidget(
      wrapApp(
        _SketchHost(
          mediaController: controller,
          saveHandler: (doc, bg) async =>
              throw const SketchExportException('sketchExportFailed'),
        ),
      ),
    );
    await tester.tap(find.text('open-sketch'));
    await tester.pumpAndSettle();
    await drawStroke(tester);
    await tester.tap(find.byTooltip('Insert'));
    await tester.pumpAndSettle();
    expect(find.byType(SketchEditorPage), findsOneWidget);
    expect(
      AppSnackBarManager().activeToasts.any(
        (t) => t.notification.message == "Couldn't export the sketch.",
      ),
      isTrue,
    );
    expect(controller.imagePaths, isEmpty);
    // Let the auto-dismiss timer and reverse animation finish.
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });
}
