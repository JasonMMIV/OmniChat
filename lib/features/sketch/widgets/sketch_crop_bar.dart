import 'package:flutter/material.dart';

import '../../../core/services/haptics.dart';
import '../../../core/services/sketch/sketch_export_policy.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../controllers/sketch_editor_controller.dart';

String _cropRatioLabel(AppLocalizations l10n, SketchCropRatio ratio) {
  switch (ratio) {
    case SketchCropRatio.free:
      return l10n.sketchCropRatioFree;
    case SketchCropRatio.original:
      return l10n.sketchCropRatioOriginal;
    case SketchCropRatio.square:
      return '1:1';
    case SketchCropRatio.landscape4x3:
      return '4:3';
    case SketchCropRatio.portrait3x4:
      return '3:4';
    case SketchCropRatio.wide16x9:
      return '16:9';
    case SketchCropRatio.tall9x16:
      return '9:16';
  }
}

/// Bottom action bar shown while cropping a background image.
class SketchCropBar extends StatelessWidget {
  const SketchCropBar({super.key, required this.controller});

  final SketchEditorController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final l10n = AppLocalizations.of(context)!;
        final cs = Theme.of(context).colorScheme;
        final px = controller.cropPreviewPixels;
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 36,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final ratio in SketchCropRatio.values)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: _RatioChip(
                                label: _cropRatioLabel(l10n, ratio),
                                selected: controller.cropRatio == ratio,
                                onTap: () {
                                  Haptics.light();
                                  controller.setCropRatio(ratio);
                                },
                              ),
                            ),
                          TextButton.icon(
                            onPressed: () {
                              Haptics.light();
                              controller.resetCrop();
                            },
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              minimumSize: const Size(0, 34),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: const Icon(Lucide.RotateCcw, size: 15),
                            label: Text(l10n.sketchCropReset),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: controller.cancelCropMode,
                        child: Text(l10n.sketchCancel),
                      ),
                      if (px != null)
                        Flexible(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: cs.onSurface.withValues(alpha: 0.07),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${px.width} × ${px.height}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: cs.onSurface,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      FilledButton.icon(
                        onPressed: () {
                          Haptics.light();
                          controller.applyCrop();
                        },
                        icon: const Icon(Lucide.Check, size: 18),
                        label: Text(l10n.sketchCropApply),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RatioChip extends StatelessWidget {
  const _RatioChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: selected
          ? cs.secondaryContainer
          : cs.onSurface.withValues(alpha: 0.07),
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: selected ? cs.onSecondaryContainer : cs.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
