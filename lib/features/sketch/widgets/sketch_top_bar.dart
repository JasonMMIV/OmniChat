import 'package:flutter/material.dart';

import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../controllers/sketch_editor_controller.dart';

class SketchTopBar extends StatelessWidget {
  const SketchTopBar({
    super.key,
    required this.controller,
    required this.isExporting,
    required this.onClose,
    required this.onInsert,
    required this.onClear,
    required this.onPaper,
  });

  final SketchEditorController controller;
  final bool isExporting;
  final VoidCallback onClose;
  final VoidCallback onInsert;
  final VoidCallback onClear;
  final VoidCallback onPaper;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final canInsert = controller.canInsert && !isExporting;
        final iconColor = cs.onSurface;
        final disabledColor = cs.onSurface.withValues(alpha: 0.4);

        Widget barIcon({
          required String tooltip,
          required IconData icon,
          required VoidCallback? onPressed,
          double size = 20,
        }) {
          final enabled = onPressed != null;
          return IconButton(
            tooltip: tooltip,
            constraints: const BoxConstraints.tightFor(width: 44, height: 44),
            padding: EdgeInsets.zero,
            style: IconButton.styleFrom(
              minimumSize: const Size(44, 44),
              maximumSize: const Size(44, 44),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: Icon(
              icon,
              size: size,
              color: enabled ? iconColor : disabledColor,
            ),
            onPressed: onPressed,
          );
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final compact = width < 400;
            if (controller.isCropping) {
              return SizedBox(
                height: 56,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: compact ? 2 : 4),
                  child: Row(
                    children: [
                      barIcon(
                        tooltip: l10n.sketchCancel,
                        icon: Lucide.X,
                        size: 22,
                        onPressed: isExporting
                            ? null
                            : controller.cancelCropMode,
                      ),
                      Expanded(
                        child: Text(
                          l10n.sketchCropTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }
            final showTitle = !compact && (!isExporting || width >= 420);
            final hideHistory = isExporting && width < 380;

            final close = barIcon(
              tooltip: l10n.sketchCancel,
              icon: Lucide.X,
              size: 22,
              onPressed: isExporting ? null : onClose,
            );

            final actions = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!hideHistory) ...[
                  barIcon(
                    tooltip: l10n.sketchUndo,
                    icon: Lucide.Undo2,
                    onPressed: controller.canUndo && !isExporting
                        ? controller.undo
                        : null,
                  ),
                  barIcon(
                    tooltip: l10n.sketchRedo,
                    icon: Lucide.Redo2,
                    onPressed: controller.canRedo && !isExporting
                        ? controller.redo
                        : null,
                  ),
                  if (controller.hasSelection)
                    barIcon(
                      tooltip: l10n.sketchDeleteSelection,
                      icon: Lucide.CircleX,
                      onPressed: isExporting
                          ? null
                          : controller.deleteSelection,
                    ),
                  barIcon(
                    tooltip: l10n.sketchClear,
                    icon: Lucide.Trash2,
                    onPressed: controller.hasElements && !isExporting
                        ? onClear
                        : null,
                  ),
                  barIcon(
                    tooltip: l10n.sketchPaper,
                    icon: Lucide.Ratio,
                    onPressed: isExporting ? null : onPaper,
                  ),
                ],
                SizedBox(width: hideHistory ? 4 : 6),
                IconButton.filled(
                  tooltip: isExporting
                      ? l10n.sketchExporting
                      : l10n.sketchInsert,
                  onPressed: canInsert ? onInsert : null,
                  style: IconButton.styleFrom(
                    fixedSize: const Size(44, 44),
                    minimumSize: const Size(44, 44),
                    maximumSize: const Size(44, 44),
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: isExporting
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: cs.onSurface,
                          ),
                        )
                      : const Icon(Lucide.Check, size: 22),
                ),
              ],
            );

            return SizedBox(
              height: 56,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: compact ? 2 : 4),
                child: showTitle
                    ? Row(
                        children: [
                          close,
                          Expanded(
                            child: Text(
                              l10n.sketchTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          actions,
                        ],
                      )
                    : Row(
                        children: [
                          close,
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: actions,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            );
          },
        );
      },
    );
  }
}
