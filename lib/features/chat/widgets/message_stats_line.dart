import 'package:flutter/material.dart';

import '../../../core/models/chat_message.dart';
import '../../../core/models/message_usage.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import 'message_stats_text.dart';
import 'message_usage_resolver.dart';
import 'message_usage_sheet.dart';

/// The compact stats line beside a message timestamp.
///
/// Extracted from [ChatMessageWidget] so the cost summary, hover affordance,
/// tooltip and usage-sheet entry can be tested without a full chat page fixture.
class MessageStatsLine extends StatefulWidget {
  const MessageStatsLine({super.key, required this.message});

  final ChatMessage message;

  @override
  State<MessageStatsLine> createState() => _MessageStatsLineState();
}

class _MessageStatsLineState extends State<MessageStatsLine> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final usage = resolveMessageUsage(widget.message);
    final summary = buildUsageSummary(
      usage,
      freeLabel: l10n?.messageUsageFree ?? 'Free',
      allowanceLabel: l10n?.messageUsageAllowance ?? 'Go allowance',
      listPriceLabel: l10n?.messageUsageListCost ?? 'List price',
    );
    final baseText = buildMessageStatsText(widget.message);
    final baseStyle = TextStyle(
      fontSize: 11,
      color: cs.onSurface.withValues(alpha: 0.5),
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    if (usage == null) return Text(baseText, style: baseStyle);

    final hasSummary = summary != null && summary.isNotEmpty;
    final costColor = usage.costKind == 'byokFee'
        ? (isDark ? const Color(0xFFFBBF24) : const Color(0xFFC26A00))
        : cs.onSurface.withValues(alpha: 0.78);

    final labelWidget = hasSummary
        ? Text.rich(
            TextSpan(
              style: baseStyle,
              children: [
                TextSpan(text: baseText),
                TextSpan(
                  text: ' · ',
                  style: TextStyle(color: cs.onSurface.withValues(alpha: 0.34)),
                ),
                TextSpan(
                  text: summary,
                  style: TextStyle(
                    color: costColor,
                    fontWeight: FontWeight.w500,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          )
        : Text(
            baseText,
            style: baseStyle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          );

    return Tooltip(
      message: _buildTooltip(usage, l10n),
      waitDuration: const Duration(milliseconds: 350),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => showMessageUsageSheet(context, usage),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
            decoration: BoxDecoration(
              color: _hover
                  ? cs.onSurface.withValues(alpha: isDark ? 0.08 : 0.06)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(child: labelWidget),
                const SizedBox(width: 2),
                Icon(
                  Lucide.ChevronRight,
                  size: 11,
                  color: cs.onSurface.withValues(alpha: _hover ? 0.72 : 0.36),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _buildTooltip(MessageUsage usage, AppLocalizations? l10n) {
    final hint =
        l10n?.messageUsageStatsTooltipHint ?? 'Tap to view usage details';
    final kind = usage.costKind;
    final sourceName = _shortSourceName(usage.costSource, l10n);
    final sourceSuffix = sourceName == null ? '' : ' ($sourceName)';
    if (kind != null) {
      switch (kind) {
        case 'actual':
          final label = l10n?.messageUsageCost ?? 'Charged';
          return '$label$sourceSuffix · $hint';
        case 'byokFee':
          final label = l10n?.messageUsageByokFee ?? 'Service fee';
          return '$label$sourceSuffix · $hint';
        case 'customEstimate':
        case 'providerEstimate':
        case 'referenceEstimate':
          final label = l10n?.messageUsageEstimated ?? 'Estimated';
          return '$label$sourceSuffix · $hint';
        case 'unknown':
          final label = l10n?.messageUsageUnknown ?? 'Not available';
          return '$label · $hint';
      }
    }
    return hint;
  }

  static String? _shortSourceName(String? source, AppLocalizations? l10n) {
    switch (source) {
      case 'openrouterUsage':
      case 'openrouterModels':
        return 'OpenRouter';
      case 'tokenrouterPricing':
        return 'TokenRouter';
      case 'modelsDev':
        return 'models.dev';
      case 'customOverride':
        return l10n?.messageUsageCustomSource ?? 'Custom price';
      case 'opencodeUsage':
        return 'OpenCode';
      case 'mixed':
        return l10n?.messageUsageMixedSource ?? 'Mixed (actual + estimated)';
      default:
        return null;
    }
  }
}
