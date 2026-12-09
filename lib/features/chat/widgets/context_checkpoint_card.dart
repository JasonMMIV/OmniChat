import 'package:flutter/material.dart';
import 'package:gpt_markdown/gpt_markdown.dart';

import '../../../core/models/context_checkpoint.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../theme/app_font_weights.dart';

class ContextCheckpointCard extends StatefulWidget {
  const ContextCheckpointCard({
    super.key,
    required this.checkpoint,
    required this.active,
    this.sourceDeleted = false,
    this.coveredByIsolation = false,
    this.sourceChanged = false,
    this.summaryTooLarge = false,
    this.defaultExpanded = false,
    this.onEdit,
    this.onRestoreOriginal,
    this.onRecompress,
    this.onRevoke,
    this.onRestore,
    this.onDelete,
  });

  final ContextCheckpoint checkpoint;
  final bool active;
  final bool sourceDeleted;
  final bool coveredByIsolation;
  final bool sourceChanged;
  final bool summaryTooLarge;
  final bool defaultExpanded;

  final VoidCallback? onEdit;
  final VoidCallback? onRestoreOriginal;
  final VoidCallback? onRecompress;
  final VoidCallback? onRevoke;
  final VoidCallback? onRestore;
  final VoidCallback? onDelete;

  @override
  State<ContextCheckpointCard> createState() => _ContextCheckpointCardState();
}

class _ContextCheckpointCardState extends State<ContextCheckpointCard> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.defaultExpanded;
  }

  @override
  Widget build(BuildContext context) {
    return widget.active ? _buildActive(context) : _buildRevoked(context);
  }

  Widget _buildActive(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cp = widget.checkpoint;
    final cardColor = isDark
        ? Colors.white.withValues(alpha: 0.045)
        : cs.primary.withValues(alpha: 0.055);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: cs.primary.withValues(alpha: 0.18),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: cs.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(Lucide.Layers, size: 16, color: cs.primary),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.checkpointCardTitle,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: AppFontWeights.semibold,
                                color: cs.onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              l10n.checkpointCardTokens(
                                _k(cp.sourceTokens),
                                _k(cp.summaryTokens),
                              ),
                              style: TextStyle(
                                fontSize: 11.5,
                                color: cs.onSurface.withValues(alpha: 0.55),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (widget.sourceChanged)
                        _Badge(
                          label: l10n.checkpointCardSourceChanged,
                          color: cs.error,
                        ),
                      if (widget.coveredByIsolation)
                        _Badge(
                          label: l10n.checkpointCardCoveredByIsolation,
                          color: cs.tertiary,
                        ),
                      Icon(
                        _expanded ? Lucide.ChevronUp : Lucide.ChevronDown,
                        size: 17,
                        color: cs.onSurface.withValues(alpha: 0.45),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (cp.isEdited)
                        _Badge(
                          label: l10n.checkpointCardEdited,
                          color: cs.secondary,
                        ),
                      if (widget.sourceDeleted)
                        _Badge(
                          label: l10n.checkpointCardSourceDeleted,
                          color: cs.tertiary,
                        ),
                      if (widget.summaryTooLarge)
                        _Badge(
                          label: l10n.checkpointCardSummarySmall,
                          color: cs.tertiary,
                        ),
                      if ((cp.modelId ?? '').isNotEmpty)
                        _Badge(
                          label: cp.modelId!,
                          color: cs.onSurface.withValues(alpha: 0.45),
                          subdued: true,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox(width: double.infinity),
            secondChild: _buildExpandedBody(context),
            crossFadeState: _expanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 200),
            sizeCurve: Curves.easeOutCubic,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 9),
            child: Wrap(
              spacing: 2,
              runSpacing: 2,
              children: [
                if (widget.onEdit != null)
                  _Action(
                    icon: Lucide.Pencil,
                    label: l10n.checkpointCardEdit,
                    onTap: widget.onEdit!,
                  ),
                if (widget.onRecompress != null)
                  _Action(
                    icon: Lucide.RefreshCw,
                    label: l10n.checkpointCardRecompress,
                    onTap: widget.onRecompress!,
                  ),
                if (widget.onRevoke != null)
                  _Action(
                    icon: Lucide.CircleX,
                    label: l10n.checkpointCardRevoke,
                    onTap: widget.onRevoke!,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpandedBody(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cp = widget.checkpoint;
    final cs = Theme.of(context).colorScheme;
    final markdown = GptMarkdown(
      cp.summary,
      style: TextStyle(
        fontSize: 13.5,
        height: 1.55,
        color: cs.onSurface.withValues(alpha: 0.82),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Divider(height: 1, color: cs.outlineVariant.withValues(alpha: 0.3)),
          const SizedBox(height: 10),
          SelectionContainer.maybeOf(context) != null
              ? markdown
              : SelectionArea(child: markdown),
          if (cp.isEdited && widget.onRestoreOriginal != null) ...[
            const SizedBox(height: 8),
            GestureDetector(
              onTap: widget.onRestoreOriginal,
              child: Text(
                l10n.checkpointCardRestoreOriginal,
                style: TextStyle(
                  fontSize: 12,
                  color: cs.primary,
                  fontWeight: AppFontWeights.medium,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRevoked(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: cs.onSurface.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(
            Lucide.Layers,
            size: 14,
            color: cs.onSurface.withValues(alpha: 0.4),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.checkpointCardRevoked,
              style: TextStyle(
                fontSize: 12,
                color: cs.onSurface.withValues(alpha: 0.5),
              ),
            ),
          ),
          if (widget.onRestore != null)
            _Action(
              icon: Lucide.RotateCcw,
              label: l10n.checkpointCardRestore,
              onTap: widget.onRestore!,
            ),
          if (widget.onDelete != null)
            _Action(
              icon: Lucide.Trash2,
              label: l10n.checkpointCardDelete,
              onTap: widget.onDelete!,
              destructive: true,
            ),
        ],
      ),
    );
  }

  static String _k(int tokens) {
    if (tokens >= 1000000) return '${(tokens / 1000000).toStringAsFixed(1)}M';
    if (tokens >= 1000) return '${(tokens / 1000).toStringAsFixed(1)}k';
    return '$tokens';
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.label,
    required this.color,
    this.subdued = false,
  });

  final String label;
  final Color color;
  final bool subdued;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: subdued ? 0.06 : 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          height: 1.1,
          fontWeight: AppFontWeights.medium,
          color: subdued ? color.withValues(alpha: 0.75) : color,
        ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = destructive ? cs.error : cs.onSurface.withValues(alpha: 0.62);
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: AppFontWeights.medium,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
