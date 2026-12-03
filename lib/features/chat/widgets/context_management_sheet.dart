import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../../../core/models/context_checkpoint.dart';
import '../../../core/services/haptics.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/ios_tactile.dart';
import '../../../theme/app_font_weights.dart';
import '../../home/services/context_usage_service.dart';
import '../../home/widgets/context_usage_ring.dart';
import 'context_checkpoint_card.dart';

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
    this.contextCheckpoints = const <ContextCheckpoint>[],
    this.onRefreshRecentChats,
    this.onEditCheckpoint,
    this.onRestoreOriginalCheckpoint,
    this.onRecompressCheckpoint,
    this.onRevokeCheckpoint,
    this.onRestoreCheckpoint,
    this.onDeleteCheckpoint,
  });

  final VoidCallback? onCompress;
  final VoidCallback? onClear;

  /// Drops this conversation's frozen `<recent_chats>` snapshot so the next
  /// request rebuilds it. Absent when there is no current conversation.
  final VoidCallback? onRefreshRecentChats;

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

  /// Unconditional checkpoint management list. It does not depend on a
  /// timeline anchor, so an active checkpoint can always be edited/revoked.
  final List<ContextCheckpoint> contextCheckpoints;
  final void Function(ContextCheckpoint checkpoint)? onEditCheckpoint;
  final void Function(ContextCheckpoint checkpoint)?
  onRestoreOriginalCheckpoint;
  final void Function(ContextCheckpoint checkpoint)? onRecompressCheckpoint;
  final void Function(ContextCheckpoint checkpoint)? onRevokeCheckpoint;
  final void Function(ContextCheckpoint checkpoint)? onRestoreCheckpoint;
  final void Function(ContextCheckpoint checkpoint)? onDeleteCheckpoint;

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
                    if (snapshot.rawRatio >= 0.75 &&
                        contextCheckpoints.any((c) => c.isActive))
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
                        child: Row(
                          children: [
                            Icon(
                              Lucide.TriangleAlert,
                              size: 13,
                              color: cs.tertiary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                l10n.contextManagementSuggestCompress,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: cs.tertiary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 6),
                  ],
                );
              },
            ),
          const SizedBox(height: 6),
          _CheckpointSection(
            checkpoints: contextCheckpoints,
            onEditCheckpoint: onEditCheckpoint,
            onRestoreOriginalCheckpoint: onRestoreOriginalCheckpoint,
            onRecompressCheckpoint: onRecompressCheckpoint,
            onRevokeCheckpoint: onRevokeCheckpoint,
            onRestoreCheckpoint: onRestoreCheckpoint,
            onDeleteCheckpoint: onDeleteCheckpoint,
          ),
          if (onRefreshRecentChats != null) ...[
            _OptionRow(
              icon: Lucide.RotateCcw,
              label: l10n.contextManagementRefreshRecentChats,
              description: l10n.contextManagementRefreshRecentChatsDesc,
              onTap: () {
                Haptics.light();
                onRefreshRecentChats?.call();
              },
            ),
            const SizedBox(height: 8),
          ],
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

class _CheckpointSection extends StatelessWidget {
  const _CheckpointSection({
    required this.checkpoints,
    this.onEditCheckpoint,
    this.onRestoreOriginalCheckpoint,
    this.onRecompressCheckpoint,
    this.onRevokeCheckpoint,
    this.onRestoreCheckpoint,
    this.onDeleteCheckpoint,
  });

  final List<ContextCheckpoint> checkpoints;
  final void Function(ContextCheckpoint checkpoint)? onEditCheckpoint;
  final void Function(ContextCheckpoint checkpoint)?
  onRestoreOriginalCheckpoint;
  final void Function(ContextCheckpoint checkpoint)? onRecompressCheckpoint;
  final void Function(ContextCheckpoint checkpoint)? onRevokeCheckpoint;
  final void Function(ContextCheckpoint checkpoint)? onRestoreCheckpoint;
  final void Function(ContextCheckpoint checkpoint)? onDeleteCheckpoint;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final ordered = List<ContextCheckpoint>.of(checkpoints)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final active = ordered.where((c) => c.isActive).toList(growable: false);
    final revoked = ordered
        .where((c) => c.status == ContextCheckpointStatus.revoked)
        .toList(growable: false);
    final visible = <ContextCheckpoint>[...active, ...revoked];
    if (visible.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          l10n.contextManagementNoCheckpoints,
          style: TextStyle(
            fontSize: 12.5,
            color: cs.onSurface.withValues(alpha: 0.5),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 2, top: 2),
          child: Text(
            l10n.contextManagementCheckpointsTitle,
            style: TextStyle(
              fontSize: 11.5,
              letterSpacing: 0.2,
              fontWeight: AppFontWeights.semibold,
              color: cs.onSurface.withValues(alpha: 0.5),
            ),
          ),
        ),
        for (final checkpoint in visible)
          ContextCheckpointCard(
            checkpoint: checkpoint,
            active: checkpoint.isActive,
            sourceDeleted: false,
            summaryTooLarge:
                checkpoint.sourceTokens > 0 &&
                checkpoint.summaryTokens >=
                    (checkpoint.sourceTokens * 0.5).round(),
            onEdit: onEditCheckpoint == null
                ? null
                : () => onEditCheckpoint!(checkpoint),
            onRestoreOriginal: onRestoreOriginalCheckpoint == null
                ? null
                : () => onRestoreOriginalCheckpoint!(checkpoint),
            onRecompress: onRecompressCheckpoint == null || !checkpoint.isActive
                ? null
                : () => onRecompressCheckpoint!(checkpoint),
            onRevoke: onRevokeCheckpoint == null || !checkpoint.isActive
                ? null
                : () => onRevokeCheckpoint!(checkpoint),
            onRestore: onRestoreCheckpoint == null || checkpoint.isActive
                ? null
                : () => onRestoreCheckpoint!(checkpoint),
            onDelete: onDeleteCheckpoint == null || checkpoint.isActive
                ? null
                : () => onDeleteCheckpoint!(checkpoint),
          ),
        const SizedBox(height: 4),
      ],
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
