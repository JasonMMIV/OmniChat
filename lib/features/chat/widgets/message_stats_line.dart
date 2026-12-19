import 'package:flutter/material.dart';

import '../../../core/models/chat_message.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import 'message_stats_text.dart';
import 'message_usage_resolver.dart';
import 'message_usage_sheet.dart';

/// The compact stats line beside a message timestamp.
///
/// Extracted from [ChatMessageWidget] so the cost summary, hover affordance,
/// and usage-sheet entry can be tested without a full chat page fixture.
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
    final text = buildMessageStatsText(widget.message, usageSummary: summary);
    final baseStyle = TextStyle(
      fontSize: 11,
      color: cs.onSurface.withValues(alpha: 0.5),
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    if (usage == null) return Text(text, style: baseStyle);

    final labelWidget = Text(
      text,
      style: baseStyle,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );

    return MouseRegion(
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
    );
  }
}
