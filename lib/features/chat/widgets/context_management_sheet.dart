import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../../../core/services/haptics.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/ios_tactile.dart';
import '../../../theme/app_font_weights.dart';
import '../../home/services/context_usage_service.dart';
import '../../home/widgets/context_usage_ring.dart';

/// Bottom sheet for mobile: compress context or isolate context.
class ContextManagementSheet extends StatelessWidget {
  const ContextManagementSheet({
    super.key,
    this.onCompress,
    this.onClear,
    this.clearLabel,
    this.clearDescription,
    this.clearIcon,
    this.contextUsage,
  });

  final VoidCallback? onCompress;
  final VoidCallback? onClear;

  /// Label of the isolate/restore row. Pass [clearLabel], [clearDescription]
  /// and [clearIcon] together (see `HomePageController.clearContext*`); each
  /// null falls back to the not-isolated copy, so a partial pass would render
  /// a mixed row.
  final String? clearLabel;

  /// Description of the isolate/restore row. Null falls back to the
  /// not-isolated (隔離上下文) description.
  final String? clearDescription;

  /// Icon of the isolate/restore row. Null falls back to the not-isolated
  /// (隔離上下文) icon.
  final IconData? clearIcon;

  /// When set, a usage header row is shown above the options. While the
  /// context window is unknown it still shows `used / ... Token` without a
  /// percentage; only an absent snapshot collapses the row.
  final ValueListenable<ContextUsageSnapshot?>? contextUsage;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final bg = Theme.of(context).colorScheme.surface;
    final cs = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: cs.onSurface.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          if (contextUsage == null)
            const SizedBox(height: 16)
          else
            // The header itself collapses when there is no snapshot; the
            // outer listener keeps the original 16px gap in that case instead
            // of reserving a header slot for nothing.
            ValueListenableBuilder<ContextUsageSnapshot?>(
              valueListenable: contextUsage!,
              builder: (context, snapshot, _) {
                if (snapshot == null) return const SizedBox(height: 16);
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 10),
                    ContextUsageMenuHeader(
                      listenable: contextUsage!,
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                    ),
                    const SizedBox(height: 6),
                  ],
                );
              },
            ),
          _OptionRow(
            icon: Lucide.package2,
            label: l10n.compressContext,
            description: l10n.compressContextDesc,
            onTap: () {
              Haptics.light();
              onCompress?.call();
            },
          ),
          const SizedBox(height: 8),
          _OptionRow(
            icon: clearIcon ?? Lucide.SeparatorHorizontal,
            label: clearLabel ?? l10n.bottomToolsSheetIsolateContext,
            description:
                clearDescription ?? l10n.bottomToolsSheetIsolateContextDesc,
            onTap: () {
              Haptics.light();
              onClear?.call();
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.icon,
    required this.label,
    required this.description,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String description;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? Colors.white10 : const Color(0xFFF2F3F5);
    final radius = BorderRadius.circular(14);

    return IosCardPress(
      baseColor: cardColor,
      borderRadius: radius,
      pressedScale: 0.98,
      duration: const Duration(milliseconds: 260),
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Icon(icon, size: 22, color: cs.onSurface),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: AppFontWeights.semibold,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 13,
                    color: cs.onSurface.withValues(alpha: 0.55),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
