import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:image_gallery_saver_plus/image_gallery_saver_plus.dart';
import 'package:share_plus/share_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;

import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/snackbar.dart';
import '../../../shared/widgets/ios_tactile.dart';
import '../../../utils/clipboard_images.dart';
import '../../../utils/platform_utils.dart';

import 'package:super_clipboard/super_clipboard.dart';

import 'dart:ui' as ui;

Future<void> showImagePreviewSheet(
  BuildContext context, {
  required File file,
  File? previewFile,
  VoidCallback? onAnnotate,
}) async {
  // On desktop platforms, show a custom dialog instead of bottom sheet
  if (PlatformUtils.isDesktopTarget) {
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => _ImagePreviewDesktopDialog(
        file: file,
        previewFile: previewFile,
        onAnnotate: onAnnotate,
      ),
    );
    return;
  }

  final cs = Theme.of(context).colorScheme;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    // The preview handles its own vertical gestures (pinch/pan). The route's
    // drag detector would otherwise steal single-finger pans from the
    // InteractiveViewer. The sheet is still draggable via its handle.
    enableDrag: false,
    backgroundColor: cs.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (ctx) => SafeArea(
      top: false,
      child: _ImagePreviewSheet(
        file: file,
        previewFile: previewFile,
        onAnnotate: onAnnotate,
      ),
    ),
  );
}

class _ImagePreviewDesktopDialog extends StatefulWidget {
  const _ImagePreviewDesktopDialog({
    required this.file,
    this.previewFile,
    this.onAnnotate,
  });
  final File file;
  final File? previewFile;
  final VoidCallback? onAnnotate;

  @override
  State<_ImagePreviewDesktopDialog> createState() =>
      _ImagePreviewDesktopDialogState();
}

class _ImagePreviewDesktopDialogState
    extends State<_ImagePreviewDesktopDialog> {
  bool _saving = false;
  final ScrollController _scrollCtrl = ScrollController();

  Rect _shareAnchorRect(BuildContext context) {
    try {
      final box = context.findRenderObject() as RenderBox?;
      if (box != null &&
          box.hasSize &&
          box.size.width > 0 &&
          box.size.height > 0) {
        final offset = box.localToGlobal(Offset.zero);
        return offset & box.size;
      }
    } catch (_) {}
    final size = MediaQuery.sizeOf(context);
    final center = Offset(size.width / 2, size.height / 2);
    return Rect.fromCenter(center: center, width: 1, height: 1);
  }

  Future<void> _onShare(BuildContext context) async {
    final filename = widget.file.uri.pathSegments.isNotEmpty
        ? widget.file.uri.pathSegments.last
        : 'image.png';
    try {
      final result = await Share.shareXFiles([
        XFile(widget.file.path, mimeType: 'image/png', name: filename),
      ], sharePositionOrigin: _shareAnchorRect(context));
      if (result.status == ShareResultStatus.success && mounted) {
        Navigator.of(context).maybePop();
      }
    } catch (e) {
      final l10n = AppLocalizations.of(context)!;
      showAppSnackBar(
        context,
        message: l10n.messageExportSheetExportFailed('$e'),
        type: NotificationType.error,
      );
    }
  }

  Future<void> _onSaveDesktop() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final l10n = AppLocalizations.of(context)!;
      final Uint8List bytes = await widget.file.readAsBytes();
      if (bytes.isEmpty) {
        showAppSnackBar(
          context,
          message: l10n.imageViewerPageSaveFailed('empty-bytes'),
          type: NotificationType.error,
        );
        return;
      }

      final ext = p.extension(widget.file.path).isNotEmpty
          ? p.extension(widget.file.path)
          : '.png';
      final defaultName = 'kelivo-${DateTime.now().millisecondsSinceEpoch}$ext';
      final allowed = [ext.replaceFirst('.', '').toLowerCase()];
      final String? savePath = await FilePicker.platform.saveFile(
        dialogTitle: l10n.imageViewerPageSaveButton,
        fileName: defaultName,
        type: FileType.custom,
        allowedExtensions: allowed,
      );
      if (savePath == null) {
        return; // cancelled
      }

      await File(savePath).parent.create(recursive: true);
      await File(savePath).writeAsBytes(bytes);

      if (!mounted) return;
      showAppSnackBar(
        context,
        message: l10n.imageViewerPageSaveSuccess,
        type: NotificationType.success,
      );
      Navigator.of(context).maybePop();
    } catch (e) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      showAppSnackBar(
        context,
        message: l10n.imageViewerPageSaveFailed(e.toString()),
        type: NotificationType.error,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _onCopy() async {
    // Prefer super_clipboard for robust cross-platform image copy
    bool ok = false;
    try {
      final clipboard = SystemClipboard.instance;
      if (clipboard != null) {
        final path = widget.file.path;
        final bytes = await File(path).readAsBytes();
        if (bytes.isNotEmpty) {
          final ext = p.extension(path).toLowerCase();
          String format = 'png';
          Uint8List outBytes = bytes;
          if (ext == '.png') {
            format = 'png';
          } else if (ext == '.jpg' || ext == '.jpeg') {
            format = 'jpeg';
          } else if (ext == '.gif') {
            format = 'gif';
          } else if (ext == '.webp') {
            format = 'webp';
          } else {
            // Convert unknown formats to PNG via image codec
            try {
              final codec = await ui.instantiateImageCodec(bytes);
              final frame = await codec.getNextFrame();
              final data = await frame.image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              if (data != null) {
                outBytes = data.buffer.asUint8List();
                format = 'png';
              }
            } catch (_) {}
          }

          // Build clipboard item with suggested name
          String suggestedName = p.basename(path);
          if (format == 'png' &&
              !suggestedName.toLowerCase().endsWith('.png')) {
            suggestedName = p.setExtension(suggestedName, '.png');
          }
          final item = DataWriterItem(suggestedName: suggestedName);
          switch (format) {
            case 'png':
              item.add(Formats.png(outBytes));
              break;
            case 'jpeg':
              item.add(Formats.jpeg(outBytes));
              break;
            case 'gif':
              item.add(Formats.gif(outBytes));
              break;
            case 'webp':
              item.add(Formats.webp(outBytes));
              break;
          }
          await clipboard.write([item]);
          ok = true;
        }
      }
    } catch (_) {
      ok = false;
    }
    // Fallback to legacy platform channel if needed
    if (!ok) {
      try {
        ok = await ClipboardImages.setImagePath(widget.file.path);
      } catch (_) {}
    }
    final l10n = AppLocalizations.of(context)!;
    if (!mounted) return;
    if (ok) {
      showAppSnackBar(
        context,
        message: l10n.chatMessageWidgetCopiedToClipboard,
        type: NotificationType.success,
      );
    } else {
      // Reuse export failed message to avoid adding new l10n
      showAppSnackBar(
        context,
        message: l10n.messageExportSheetExportFailed('copy-failed'),
        type: NotificationType.error,
      );
    }
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    return Dialog(
      elevation: 12,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: 720,
          minWidth: 520,
          maxHeight: 720,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Material(
            color: cs.surface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                  child: Row(
                    children: [
                      Text(
                        l10n.assistantEditPreviewTitle,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      if (widget.onAnnotate != null) ...[
                        _DesktopIconButton(
                          tooltip: l10n.sketchAnnotateTooltip,
                          onTap: widget.onAnnotate,
                          icon: const Icon(Lucide.Pencil, size: 18),
                        ),
                        const SizedBox(width: 6),
                      ],
                      _DesktopIconButton(
                        tooltip: l10n.shareProviderSheetCopyButton,
                        onTap: _onCopy,
                        icon: const Icon(Icons.copy_outlined, size: 18),
                      ),
                      const SizedBox(width: 6),
                      _DesktopIconButton(
                        tooltip: l10n.settingsPageShare,
                        onTap: () => _onShare(context),
                        icon: const Icon(Icons.share_outlined, size: 18),
                      ),
                      const SizedBox(width: 6),
                      _DesktopIconButton(
                        tooltip: l10n.imageViewerPageSaveButton,
                        onTap: _saving ? null : _onSaveDesktop,
                        icon: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CupertinoActivityIndicator(radius: 9),
                              )
                            : const Icon(Icons.download_outlined, size: 18),
                      ),
                      const SizedBox(width: 6),
                      _DesktopIconButton(
                        tooltip: l10n.sideDrawerCancel,
                        onTap: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.close, size: 18),
                      ),
                    ],
                  ),
                ),

                // Content
                Expanded(
                  child: Scrollbar(
                    controller: _scrollCtrl,
                    thumbVisibility: true,
                    child: SingleChildScrollView(
                      controller: _scrollCtrl,
                      padding: const EdgeInsets.all(16),
                      child: Center(
                        child: Card(
                          elevation: 0,
                          color: cs.surface,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: cs.outline.withOpacity(0.08),
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Image.file(
                            widget.previewFile ?? widget.file,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ImagePreviewSheet extends StatefulWidget {
  const _ImagePreviewSheet({
    required this.file,
    this.previewFile,
    this.onAnnotate,
  });
  final File file;
  final File? previewFile;
  final VoidCallback? onAnnotate;

  @override
  State<_ImagePreviewSheet> createState() => _ImagePreviewSheetState();
}

class _DesktopIconButton extends StatefulWidget {
  const _DesktopIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.size = 36,
  });

  final Widget icon;
  final String tooltip;
  final VoidCallback? onTap;
  final double size;

  @override
  State<_DesktopIconButton> createState() => _DesktopIconButtonState();
}

class _DesktopIconButtonState extends State<_DesktopIconButton> {
  bool _hovered = false;
  bool _pressed = false;

  void _setHovered(bool v) {
    if (_hovered == v) return;
    setState(() => _hovered = v);
  }

  void _setPressed(bool v) {
    if (_pressed == v) return;
    setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bool disabled = widget.onTap == null;
    final Color baseBorder = cs.outline.withOpacity(0.16);
    final Color hoverFill = cs.onSurface.withOpacity(
      Theme.of(context).brightness == Brightness.dark ? 0.10 : 0.06,
    );
    final Color bg = _hovered ? hoverFill : Colors.transparent;
    final Color border = _hovered ? baseBorder : Colors.transparent;

    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 400),
      child: MouseRegion(
        cursor: disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
        onEnter: (_) => _setHovered(true),
        onExit: (_) {
          _setHovered(false);
          _setPressed(false);
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _setPressed(true),
          onTapUp: (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          onTap: widget.onTap,
          child: AnimatedScale(
            duration: const Duration(milliseconds: 80),
            curve: Curves.easeOutCubic,
            scale: _pressed ? 0.96 : 1.0,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              curve: Curves.easeOutCubic,
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(
                color: disabled ? Colors.transparent : bg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: disabled ? Colors.transparent : border,
                  width: 0.75,
                ),
              ),
              child: Center(
                child: IconTheme(
                  data: IconTheme.of(context).copyWith(
                    color: cs.onSurface.withOpacity(disabled ? 0.4 : 0.9),
                  ),
                  child: widget.icon,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ImagePreviewSheetState extends State<_ImagePreviewSheet> {
  final TransformationController _zoomCtrl = TransformationController();
  bool _saving = false;
  double _dragDy = 0;
  bool _draggingSheet = false;

  @override
  void dispose() {
    _zoomCtrl.dispose();
    super.dispose();
  }

  void _onHandleDragStart(DragStartDetails details) {
    setState(() => _draggingSheet = true);
  }

  void _onHandleDragUpdate(DragUpdateDetails details) {
    final next = _dragDy + details.delta.dy;
    setState(() => _dragDy = next < 0 ? 0 : next);
  }

  void _onHandleDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (_dragDy > 80 || velocity > 700) {
      Navigator.of(context).maybePop();
      return;
    }
    setState(() {
      _draggingSheet = false;
      _dragDy = 0;
    });
  }

  void _onHandleDragCancel() {
    setState(() {
      _draggingSheet = false;
      _dragDy = 0;
    });
  }

  Rect _shareAnchorRect(BuildContext context) {
    try {
      final box = context.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize) {
        final offset = box.localToGlobal(Offset.zero);
        return offset & box.size;
      }
    } catch (_) {}
    final size = MediaQuery.sizeOf(context);
    final center = Offset(size.width / 2, size.height / 2);
    return Rect.fromCenter(center: center, width: 1, height: 1);
  }

  Future<void> _onShare(BuildContext context) async {
    final filename = widget.file.uri.pathSegments.isNotEmpty
        ? widget.file.uri.pathSegments.last
        : 'image.png';
    try {
      final result = await Share.shareXFiles([
        XFile(widget.file.path, mimeType: 'image/png', name: filename),
      ], sharePositionOrigin: _shareAnchorRect(context));
      // Close only if sharing succeeds (when the platform reports it)
      if (result.status == ShareResultStatus.success && mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      final l10n = AppLocalizations.of(context)!;
      showAppSnackBar(
        context,
        message: l10n.messageExportSheetExportFailed('$e'),
        type: NotificationType.error,
      );
    }
  }

  Future<void> _onSave() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final l10n = AppLocalizations.of(context)!;
      final Uint8List bytes = await widget.file.readAsBytes();
      final name = 'kelivo-${DateTime.now().millisecondsSinceEpoch}';
      final result = await ImageGallerySaverPlus.saveImage(
        bytes,
        quality: 100,
        name: name,
      );
      bool success = false;
      if (result is Map) {
        final isSuccess =
            result['isSuccess'] == true || result['isSuccess'] == 1;
        final filePath = result['filePath'] ?? result['file_path'];
        success = isSuccess || (filePath is String && filePath.isNotEmpty);
      }
      if (success) {
        showAppSnackBar(
          context,
          message: l10n.imagePreviewSheetSaveSuccess,
          type: NotificationType.success,
        );
        // Auto-close the preview sheet after successful save
        if (mounted) {
          Navigator.of(context).pop();
        }
      } else {
        showAppSnackBar(
          context,
          message: l10n.imagePreviewSheetSaveFailed('unknown'),
          type: NotificationType.error,
        );
      }
    } catch (e) {
      final l10n = AppLocalizations.of(context)!;
      showAppSnackBar(
        context,
        message: l10n.imagePreviewSheetSaveFailed('$e'),
        type: NotificationType.error,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    return LayoutBuilder(
      builder: (context, constraints) {
        // Fixed 80%-height sheet. The visible height shrinks while the handle
        // is dragged, while the content keeps its layout, so it reads as the
        // sheet sliding down (and can be dismissed by dragging far enough).
        final sheetHeight = constraints.maxHeight * 0.8;
        final visibleHeight = (sheetHeight - _dragDy).clamp(0.0, sheetHeight);
        return AnimatedContainer(
          duration: _draggingSheet
              ? Duration.zero
              : const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          height: visibleHeight,
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.topCenter,
              minHeight: 0,
              maxHeight: sheetHeight,
              child: SizedBox(
                height: sheetHeight,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Stack(
                    children: [
                      // Zoomable image preview
                      Positioned.fill(
                        child: Column(
                          children: [
                            GestureDetector(
                              key: const ValueKey('image-preview-sheet-handle'),
                              behavior: HitTestBehavior.opaque,
                              onVerticalDragStart: _onHandleDragStart,
                              onVerticalDragUpdate: _onHandleDragUpdate,
                              onVerticalDragEnd: _onHandleDragEnd,
                              onVerticalDragCancel: _onHandleDragCancel,
                              child: SizedBox(
                                height: 24,
                                child: Center(
                                  child: Container(
                                    width: 40,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: cs.onSurface.withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Expanded(
                              child: Padding(
                                // Keep the bottom action bar from covering the image.
                                padding: const EdgeInsets.only(bottom: 80),
                                child: LayoutBuilder(
                                  builder: (context, constraints) {
                                    final viewportWidth = constraints.maxWidth;
                                    final viewportHeight =
                                        constraints.maxHeight;
                                    return Card(
                                      elevation: 0,
                                      color: cs.surface,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                        side: BorderSide(
                                          color: cs.outline.withOpacity(0.08),
                                        ),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: InteractiveViewer(
                                        transformationController: _zoomCtrl,
                                        minScale: 1.0,
                                        maxScale: 5.0,
                                        constrained: false,
                                        child: ConstrainedBox(
                                          constraints: BoxConstraints(
                                            minWidth: viewportWidth,
                                            minHeight: viewportHeight,
                                          ),
                                          child: Center(
                                            child: Image.file(
                                              widget.previewFile ?? widget.file,
                                              width: viewportWidth,
                                              fit: BoxFit.fitWidth,
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Bottom action bar
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: SafeArea(
                          top: false,
                          child: Container(
                            decoration: BoxDecoration(
                              color: cs.surface,
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.06),
                                  blurRadius: 16,
                                  offset: const Offset(0, -2),
                                ),
                              ],
                            ),
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                            child: Row(
                              children: [
                                // Left small square share button (no ripple)
                                Builder(
                                  builder: (btnCtx) => SizedBox(
                                    width: 48,
                                    height: 48,
                                    child: IosCardPress(
                                      onTap: () => _onShare(btnCtx),
                                      borderRadius: BorderRadius.circular(12),
                                      baseColor: cs.surface,
                                      pressedBlendStrength:
                                          Theme.of(context).brightness ==
                                              Brightness.dark
                                          ? 0.14
                                          : 0.10,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: cs.outline.withOpacity(0.25),
                                          ),
                                        ),
                                        child: Center(
                                          child: Icon(
                                            Lucide.MoreVertical,
                                            color: cs.onSurface.withOpacity(
                                              0.9,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                if (widget.onAnnotate != null) ...[
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 48,
                                    height: 48,
                                    child: Tooltip(
                                      message: l10n.sketchAnnotateTooltip,
                                      child: IosCardPress(
                                        onTap: widget.onAnnotate,
                                        borderRadius: BorderRadius.circular(12),
                                        baseColor: cs.surface,
                                        pressedBlendStrength:
                                            Theme.of(context).brightness ==
                                                Brightness.dark
                                            ? 0.14
                                            : 0.10,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            border: Border.all(
                                              color: cs.outline.withOpacity(
                                                0.25,
                                              ),
                                            ),
                                          ),
                                          child: Center(
                                            child: Icon(
                                              Lucide.Pencil,
                                              color: cs.onSurface.withOpacity(
                                                0.9,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(width: 12),
                                // Right main save button (no ripple)
                                Expanded(
                                  child: SizedBox(
                                    height: 48,
                                    child: IosCardPress(
                                      onTap: _saving ? null : _onSave,
                                      borderRadius: BorderRadius.circular(12),
                                      baseColor: cs.primary,
                                      pressedBlendStrength:
                                          Theme.of(context).brightness ==
                                              Brightness.dark
                                          ? 0.14
                                          : 0.12,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: Colors.transparent,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Center(
                                          child: AnimatedSwitcher(
                                            duration: const Duration(
                                              milliseconds: 180,
                                            ),
                                            child: _saving
                                                ? const SizedBox(
                                                    key: ValueKey('saving'),
                                                    width: 18,
                                                    height: 18,
                                                    child:
                                                        CupertinoActivityIndicator(
                                                          radius: 9,
                                                        ),
                                                  )
                                                : Row(
                                                    key: const ValueKey(
                                                      'ready',
                                                    ),
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        Lucide.Download,
                                                        color: cs.onPrimary,
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Text(
                                                        l10n.imagePreviewSheetSaveImage,
                                                        style: TextStyle(
                                                          color: cs.onPrimary,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
