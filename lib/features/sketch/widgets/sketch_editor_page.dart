import 'dart:async';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../core/services/haptics.dart';
import '../../../core/services/sketch/sketch_document.dart';
import '../../../core/services/sketch/sketch_export_policy.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/snackbar.dart';
import '../../../utils/platform_utils.dart';
import '../controllers/sketch_editor_controller.dart';
import '../models/sketch_request.dart';
import '../services/sketch_exporter.dart';
import '../services/sketch_storage.dart';
import 'sketch_canvas.dart';
import 'sketch_color_picker.dart';
import 'sketch_crop_bar.dart';
import 'sketch_paper_sheet.dart';
import 'sketch_shortcuts.dart';
import 'sketch_text_dialog.dart';
import 'sketch_tool_bar.dart';
import 'sketch_top_bar.dart';

typedef SketchSaveHandler = Future<String> Function(
  SketchDocument document,
  ui.Image? backgroundImage,
);

Future<String> defaultSketchSaveHandler(
  SketchDocument document,
  ui.Image? backgroundImage,
) async {
  final result = await SketchExporter.export(document, backgroundImage);
  return SketchStorage.save(result.bytes, ext: result.ext);
}

/// Full-screen (mobile) / large dialog (desktop) sketch editor content.
class SketchEditorPage extends StatefulWidget {
  const SketchEditorPage({
    super.key,
    required this.request,
    required this.initialPaper,
    this.initialBackgroundImage,
    this.saveHandler,
  });

  final SketchRequest request;
  final SketchPaper initialPaper;
  final ui.Image? initialBackgroundImage;

  /// Test seam; defaults to export + atomic save into `upload/`.
  final SketchSaveHandler? saveHandler;

  @override
  State<SketchEditorPage> createState() => _SketchEditorPageState();
}

class _SketchEditorPageState extends State<SketchEditorPage> {
  late final SketchEditorController _controller;
  SketchPaperRatio _activeRatio = SketchPaperRatio.fitScreen;
  bool _needsFitPaper = false;
  bool _exporting = false;
  Size _canvasAreaSize = Size.zero;

  @override
  void initState() {
    super.initState();
    _controller = SketchEditorController(
      paper: widget.initialPaper,
      backgroundImage: widget.initialBackgroundImage,
    );
    if (widget.request.backgroundPath == null) {
      _activeRatio = widget.request.initialRatio;
      _needsFitPaper =
          widget.request.initialRatio == SketchPaperRatio.fitScreen;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _maybeApplyFitPaper(Size area) {
    if (!_needsFitPaper) return;
    if (area.width <= 0 || area.height <= 0) return;
    _needsFitPaper = false;
    final aspect = area.width / area.height;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final size = SketchExportPolicy.blankPaperSize(aspect);
      _controller.replacePaper(
        paper: SketchPaper(width: size.width, height: size.height),
      );
    });
  }

  String _errorMessage(AppLocalizations l10n, String code, [String? detail]) {
    switch (code) {
      case 'sketchExportTooLarge':
        return l10n.sketchExportTooLarge;
      case 'sketchSaveFailed':
        return l10n.sketchSaveFailed(detail ?? '');
      case 'sketchBackgroundTooLarge':
        return l10n.sketchBackgroundTooLarge;
      case 'sketchBackgroundDecodeFailed':
        return l10n.sketchBackgroundDecodeFailed;
      default:
        return l10n.sketchExportFailed;
    }
  }

  void _showMessage(
    String message, {
    NotificationType type = NotificationType.error,
  }) {
    if (!mounted) return;
    showAppSnackBar(context, message: message, type: type);
  }

  Future<bool> _confirmDiscard() async {
    if (!_controller.hasChanges) return true;
    final l10n = AppLocalizations.of(context)!;
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.sketchDiscardTitle),
        content: Text(l10n.sketchDiscardBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.sketchCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.sketchDiscardConfirm),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> _handleCloseRequest() async {
    if (_exporting) return;
    final confirmed = await _confirmDiscard();
    if (!confirmed || !mounted) return;
    Navigator.of(context).pop();
  }

  void _handleEscape() {
    if (_exporting) return;
    if (_controller.isCropping) {
      _controller.cancelCropMode();
      return;
    }
    if (_controller.pickingColor) {
      _controller.closeColorPicker();
      return;
    }
    if (_controller.hasSelection) {
      _controller.clearSelection();
      return;
    }
    unawaited(_handleCloseRequest());
  }

  Future<bool> _confirmChangePaper() async {
    if (!_controller.hasChanges) return true;
    final l10n = AppLocalizations.of(context)!;
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.sketchChangePaperConfirmTitle),
        content: Text(l10n.sketchChangePaperConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.sketchCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.sketchChangePaperConfirm),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> _handleClear() async {
    if (_exporting || !_controller.hasElements) return;
    final l10n = AppLocalizations.of(context)!;
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.sketchClearConfirmTitle),
        content: Text(l10n.sketchClearConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.sketchCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.sketchClear),
          ),
        ],
      ),
    );
    if (result == true && mounted) _controller.clear();
  }

  Future<void> _handleInsert() async {
    if (_exporting) return;
    if (_controller.isCropping) {
      _controller.applyCrop();
      return;
    }
    if (!_controller.canInsert) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() => _exporting = true);
    final releaseBackground = _controller.retainBackgroundForExport();
    try {
      final handler = widget.saveHandler ?? defaultSketchSaveHandler;
      final path = await handler(
        _controller.document,
        _controller.backgroundImage,
      );
      if (!mounted) return;
      Haptics.medium();
      Navigator.of(context).pop(path);
    } on SketchExportException catch (e) {
      _showMessage(_errorMessage(l10n, e.code));
    } on SketchStorageException catch (e) {
      _showMessage(_errorMessage(l10n, e.code, e.detail));
    } catch (e) {
      _showMessage(l10n.sketchExportFailed);
    } finally {
      releaseBackground();
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _handleTextTap(Offset paperPoint, double fontSize) async {
    if (_exporting) return;
    final existing = _controller.textElementAt(paperPoint.dx, paperPoint.dy);
    if (existing != null) {
      await _editTextElement(existing.text);
      return;
    }
    if (!_controller.canStartNewElement) {
      _showMessage(
        AppLocalizations.of(context)!.sketchCanvasFull,
        type: NotificationType.warning,
      );
      return;
    }
    final text = await showSketchTextDialog(context);
    if (!mounted || text == null) return;
    _controller.addText(
      text: text,
      x: paperPoint.dx,
      y: paperPoint.dy,
      fontSize: fontSize,
    );
  }

  Future<void> _editTextElement(SketchText text) async {
    if (_exporting) return;
    final value = await showSketchTextDialog(context, initialText: text.text);
    if (!mounted || value == null) return;
    _controller.updateText(id: text.id, text: value);
  }

  Future<void> _onSelectRatio(SketchPaperRatio ratio) async {
    // Annotation mode keeps the photo aspect; ratios are blank-paper only.
    if (_controller.paper.hasBackground) return;
    final area = _canvasAreaSize;
    final fitAspect = area.height > 0 ? area.width / area.height : 1.0;
    final aspect = SketchExportPolicy.resolveAspectRatio(
      ratio,
      fitAspectRatio: fitAspect,
    );
    // Selecting the ratio the paper already has must not wipe the drawing.
    if ((_controller.paper.aspectRatio - aspect).abs() < 1e-3) {
      if (_activeRatio != ratio) setState(() => _activeRatio = ratio);
      return;
    }
    if (!await _confirmChangePaper() || !mounted) return;
    final size = SketchExportPolicy.blankPaperSize(aspect);
    _controller.replacePaper(
      paper: SketchPaper(width: size.width, height: size.height),
    );
    setState(() => _activeRatio = ratio);
  }

  Future<void> _onPickBackground() async {
    if (_exporting) return;
    final l10n = AppLocalizations.of(context)!;
    String? path;
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.image);
      path = result?.files.isNotEmpty == true ? result!.files.first.path : null;
    } catch (_) {
      path = null;
    }
    if (path == null || !mounted) return;
    ui.Image image;
    try {
      image = await SketchBackgroundLoader.loadFile(path);
    } on SketchBackgroundException catch (e) {
      _showMessage(_errorMessage(l10n, e.code));
      return;
    }
    if (!mounted) {
      image.dispose();
      return;
    }
    if (!await _confirmChangePaper() || !mounted) {
      image.dispose();
      return;
    }
    _controller.replacePaper(
      paper: SketchPaper(
        width: image.width.toDouble(),
        height: image.height.toDouble(),
        backgroundPath: path,
        backgroundPixelWidth: image.width,
        backgroundPixelHeight: image.height,
      ),
      backgroundImage: image,
    );
    setState(() => _activeRatio = SketchPaperRatio.fitScreen);
  }

  Future<void> _onRemoveBackground() async {
    if (_exporting || !_controller.paper.hasBackground) return;
    if (!await _confirmChangePaper() || !mounted) return;
    final aspect = _controller.paper.aspectRatio;
    final size = SketchExportPolicy.blankPaperSize(aspect);
    _controller.replacePaper(
      paper: SketchPaper(width: size.width, height: size.height),
    );
    setState(() => _activeRatio = SketchPaperRatio.fitScreen);
  }

  Future<void> _openPaperSheet() async {
    if (_exporting) return;
    await showSketchPaperSheet(
      context,
      controller: _controller,
      activeRatio: _activeRatio,
      onSelectRatio: (ratio) => unawaited(_onSelectRatio(ratio)),
      onPickBackground: () => unawaited(_onPickBackground()),
      onRemoveBackground: () => unawaited(_onRemoveBackground()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final isDesktop = PlatformUtils.isDesktopTarget;

    final body = SketchShortcuts(
      controller: _controller,
      isExporting: _exporting,
      onEscape: _handleEscape,
      onInsert: () => unawaited(_handleInsert()),
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (_controller.isCropping) {
            _controller.cancelCropMode();
            return;
          }
          unawaited(_handleCloseRequest());
        },
        child: ColoredBox(
          color: cs.surface,
          child: SafeArea(
            top: !isDesktop,
            bottom: !isDesktop,
            child: ListenableBuilder(
              listenable: _controller,
              builder: (context, _) {
                return Column(
                  children: [
                    SketchTopBar(
                      controller: _controller,
                      isExporting: _exporting,
                      onClose: () => unawaited(_handleCloseRequest()),
                      onInsert: () => unawaited(_handleInsert()),
                      onClear: () => unawaited(_handleClear()),
                      onPaper: () => unawaited(_openPaperSheet()),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            _canvasAreaSize = constraints.biggest;
                            final waitingForFit =
                                _needsFitPaper &&
                                constraints.biggest.width > 0 &&
                                constraints.biggest.height > 0;
                            _maybeApplyFitPaper(constraints.biggest);
                            if (waitingForFit) {
                              // Avoid flashing the square placeholder paper for
                              // one frame before the fit-screen paper applies.
                              return const SizedBox.expand();
                            }
                            return Stack(
                              children: [
                                Positioned.fill(
                                  child: SketchCanvas(
                                    controller: _controller,
                                    hintText:
                                        _controller.paper.hasBackground &&
                                            !_controller.hasChanges
                                        ? l10n.sketchAnnotateHint
                                        : l10n.sketchEmptyHint,
                                    onTextTap: (point, fontSize) => unawaited(
                                      _handleTextTap(point, fontSize),
                                    ),
                                    onTextEdit: (element) => unawaited(
                                      _editTextElement(element.text),
                                    ),
                                    onCanvasFull: () => _showMessage(
                                      l10n.sketchCanvasFull,
                                      type: NotificationType.warning,
                                    ),
                                  ),
                                ),
                                if (_controller.pickingColor &&
                                    !_controller.isCropping)
                                  Align(
                                    alignment: Alignment.bottomCenter,
                                    child: Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          maxWidth: 480,
                                        ),
                                        child: SketchColorPicker(
                                          controller: _controller,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                    _controller.isCropping
                        ? SketchCropBar(controller: _controller)
                        : SketchToolBar(controller: _controller),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );

    if (isDesktop) {
      return Material(color: cs.surface, child: body);
    }
    return Scaffold(
      backgroundColor: cs.surface,
      resizeToAvoidBottomInset: false,
      body: body,
    );
  }
}
