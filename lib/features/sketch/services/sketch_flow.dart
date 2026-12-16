import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/services/sketch/sketch_document.dart';
import '../../../core/services/sketch/sketch_export_policy.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/snackbar.dart';
import '../../../utils/platform_utils.dart';
import '../models/sketch_request.dart';
import '../widgets/sketch_editor_page.dart';
import 'sketch_exporter.dart';

/// Opens the sketch editor and returns the saved attachment path, or null when
/// the user cancels / the background image cannot be decoded.
///
/// Does not import the composer controller: `HomePageController` wires the
/// returned path into `addImages` / `replaceImageAt`.
class SketchFlow {
  SketchFlow._();

  static Future<String?> open(
    BuildContext context, {
    required SketchRequest request,
    SketchSaveHandler? saveHandler,
  }) async {
    final l10n = AppLocalizations.of(context);
    ui.Image? backgroundImage;
    SketchPaper paper;

    if (request.backgroundPath != null) {
      try {
        backgroundImage = await SketchBackgroundLoader.loadFile(
          request.backgroundPath!,
        );
      } on SketchBackgroundException catch (e) {
        if (context.mounted && l10n != null) {
          showAppSnackBar(
            context,
            message: e.code == 'sketchBackgroundTooLarge'
                ? l10n.sketchBackgroundTooLarge
                : l10n.sketchBackgroundDecodeFailed,
            type: NotificationType.error,
          );
        }
        return null;
      }
      paper = SketchPaper(
        width: backgroundImage.width.toDouble(),
        height: backgroundImage.height.toDouble(),
        backgroundPath: request.backgroundPath,
        backgroundPixelWidth: backgroundImage.width,
        backgroundPixelHeight: backgroundImage.height,
      );
    } else {
      final aspect = SketchExportPolicy.resolveAspectRatio(
        request.initialRatio,
        fitAspectRatio: 1.0,
      );
      final size = SketchExportPolicy.blankPaperSize(aspect);
      paper = SketchPaper(width: size.width, height: size.height);
    }

    if (!context.mounted) {
      backgroundImage?.dispose();
      return null;
    }

    if (PlatformUtils.isDesktopTarget) {
      final screen = MediaQuery.sizeOf(context);
      final width = math.min(1200.0, screen.width * 0.9);
      final height = math.min(800.0, screen.height * 0.9);
      return showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => Dialog(
          insetPadding: const EdgeInsets.all(24),
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: SizedBox(
            width: width,
            height: height,
            child: SketchEditorPage(
              request: request,
              initialPaper: paper,
              initialBackgroundImage: backgroundImage,
              saveHandler: saveHandler,
            ),
          ),
        ),
      );
    }

    return Navigator.of(context).push<String>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => SketchEditorPage(
          request: request,
          initialPaper: paper,
          initialBackgroundImage: backgroundImage,
          saveHandler: saveHandler,
        ),
      ),
    );
  }
}
