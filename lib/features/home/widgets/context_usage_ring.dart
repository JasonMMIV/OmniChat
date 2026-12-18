// Context usage ring + menu/sheet header (docs/context_usage_ring_plan.md v2).
//
// The ring mirrors AnyBuff's Composer TokenRing: 12 o'clock start, round
// caps, three color bands (primary / amber at 70% / error at 90%) and a
// pulsing fade while a response is streaming. Stateful on purpose — frequent
// ChatInputBar rebuilds must never restart the value animation from zero.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/services/pricing/conversation_cost_summary.dart';
import '../../../l10n/app_localizations.dart';
import '../../../theme/app_font_weights.dart';
import '../../../utils/usd_format.dart';
import '../services/context_usage_service.dart';

/// Color bands: < 70% primary, 70–89% warning amber, >= 90% error red.
/// Top-level so the thresholds are testable without pumping the widget.
Color contextUsageColorForRatio(BuildContext context, double ratio) {
  final cs = Theme.of(context).colorScheme;
  if (ratio >= 0.90) return cs.error;
  if (ratio >= 0.70) return Colors.orange.shade600;
  return cs.primary;
}

/// Circular usage indicator. [ratio] must already be clamped 0..1
/// ([ContextUsageSnapshot.ratio]).
class ContextUsageRing extends StatefulWidget {
  const ContextUsageRing({
    super.key,
    required this.ratio,
    this.size = 20,
    this.strokeWidth = 2.6,
    this.running = false,
    this.trackColor,
  });

  final double ratio;
  final double size;
  final double strokeWidth;

  /// Pulsing fade while a response is streaming.
  final bool running;

  /// Track color; defaults to onSurface @ 10%.
  final Color? trackColor;

  @override
  State<ContextUsageRing> createState() => _ContextUsageRingState();
}

class _ContextUsageRingState extends State<ContextUsageRing>
    with TickerProviderStateMixin {
  static const Duration _valueDuration = Duration(milliseconds: 250);

  late final AnimationController _value;
  late final AnimationController _pulse;
  late final Animation<double> _pulseOpacity;
  Animation<double>? _ratioAnim;
  late double _displayedRatio;
  late double _targetRatio;

  @override
  void initState() {
    super.initState();
    _displayedRatio = widget.ratio.clamp(0.0, 1.0).toDouble();
    _targetRatio = _displayedRatio;
    _value = AnimationController(vsync: this, duration: _valueDuration);
    _value.addListener(_onValueChanged);
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _pulseOpacity = Tween<double>(begin: 1.0, end: 0.55).animate(_pulse);
    if (widget.running) _pulse.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant ContextUsageRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.running != oldWidget.running) {
      if (widget.running) {
        _pulse.repeat(reverse: true);
      } else {
        _pulse
          ..stop()
          ..value = 0;
      }
    }
    final target = widget.ratio.clamp(0.0, 1.0).toDouble();
    // Ignore rebuilds that repeat the in-flight target: restarting the tween
    // would reset the 250ms timer and make the ring stutter.
    if (target == _targetRatio) return;
    _targetRatio = target;
    if (target == _displayedRatio) {
      _value.stop();
      return;
    }
    // Animate from the currently displayed value — never from zero — so the
    // frequent ChatInputBar rebuilds don't flash the ring.
    _ratioAnim = Tween<double>(
      begin: _displayedRatio,
      end: target,
    ).chain(CurveTween(curve: Curves.easeOutCubic)).animate(_value);
    _value
      ..reset()
      ..forward();
  }

  void _onValueChanged() {
    final anim = _ratioAnim;
    if (anim == null) return;
    final value = anim.value.clamp(0.0, 1.0).toDouble();
    if (value == _displayedRatio) return;
    setState(() => _displayedRatio = value);
  }

  @override
  void dispose() {
    _value.removeListener(_onValueChanged);
    _value.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final track =
        widget.trackColor ??
        Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.10);
    return FadeTransition(
      opacity: _pulseOpacity,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: CustomPaint(
          painter: ContextUsageRingPainter(
            ratio: _displayedRatio,
            color: contextUsageColorForRatio(context, _displayedRatio),
            trackColor: track,
            strokeWidth: widget.strokeWidth,
          ),
        ),
      ),
    );
  }
}

/// Horizontal usage indicator for the context menu/sheet header. Mirrors
/// [ContextUsageRing]'s color bands, value animation and streaming pulse,
/// while drawing the fill as a rounded bar with a minimum 6px dot for tiny
/// non-zero ratios so low usage stays visible.
///
/// Requires a bounded width; the menu/sheet header supplies one.
class ContextUsageBar extends StatefulWidget {
  const ContextUsageBar({
    super.key,
    required this.ratio,
    this.height = 6,
    this.running = false,
    this.trackColor,
  });

  final double ratio;
  final double height;

  /// Pulsing fill fade while a response is streaming.
  final bool running;

  /// Track color; defaults to onSurface @ 10%.
  final Color? trackColor;

  static const Key trackKey = ValueKey('context-usage-bar-track');
  static const Key fillKey = ValueKey('context-usage-bar-fill');

  @override
  State<ContextUsageBar> createState() => _ContextUsageBarState();
}

class _ContextUsageBarState extends State<ContextUsageBar>
    with TickerProviderStateMixin {
  static const Duration _valueDuration = Duration(milliseconds: 250);

  late final AnimationController _value;
  late final AnimationController _pulse;
  late final Animation<double> _pulseOpacity;
  Animation<double>? _ratioAnim;
  late double _displayedRatio;
  late double _targetRatio;

  @override
  void initState() {
    super.initState();
    _displayedRatio = widget.ratio.clamp(0.0, 1.0).toDouble();
    _targetRatio = _displayedRatio;
    _value = AnimationController(vsync: this, duration: _valueDuration);
    _value.addListener(_onValueChanged);
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _pulseOpacity = Tween<double>(begin: 1.0, end: 0.55).animate(_pulse);
    if (widget.running) _pulse.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant ContextUsageBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.running != oldWidget.running) {
      if (widget.running) {
        _pulse.repeat(reverse: true);
      } else {
        _pulse
          ..stop()
          ..value = 0;
      }
    }
    final target = widget.ratio.clamp(0.0, 1.0).toDouble();
    // Ignore rebuilds that repeat the in-flight target so the bar does not
    // restart its 250ms tween on every parent rebuild.
    if (target == _targetRatio) return;
    _targetRatio = target;
    if (target == _displayedRatio) {
      _value.stop();
      return;
    }
    _ratioAnim = Tween<double>(
      begin: _displayedRatio,
      end: target,
    ).chain(CurveTween(curve: Curves.easeOutCubic)).animate(_value);
    _value
      ..reset()
      ..forward();
  }

  void _onValueChanged() {
    final anim = _ratioAnim;
    if (anim == null) return;
    final value = anim.value.clamp(0.0, 1.0).toDouble();
    if (value == _displayedRatio) return;
    setState(() => _displayedRatio = value);
  }

  @override
  void dispose() {
    _value.removeListener(_onValueChanged);
    _value.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final track =
        widget.trackColor ??
        Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.10);
    final accent = contextUsageColorForRatio(context, _displayedRatio);
    return SizedBox(
      height: widget.height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxWidth = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 0.0;
          final rawWidth = maxWidth * _displayedRatio;
          final fillWidth = _displayedRatio <= 0
              ? 0.0
              : math.min(maxWidth, math.max(widget.height, rawWidth));
          return DecoratedBox(
            key: ContextUsageBar.trackKey,
            decoration: BoxDecoration(
              color: track,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FadeTransition(
                opacity: _pulseOpacity,
                child: SizedBox(
                  key: ContextUsageBar.fillKey,
                  width: fillWidth,
                  height: widget.height,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Ring shown inside the compact context button and overflow menu rows.
///
/// The ring frame (empty track) is kept when [usage] is null or the window is
/// unknown — the button must not fall back to the plain workflow icon, which
/// changes the button's silhouette whenever a model's window is unknown.
class ContextUsageButtonIcon extends StatelessWidget {
  const ContextUsageButtonIcon({
    super.key,
    required this.usage,
    required this.loading,
    required this.color,
    this.size = 20,
    this.strokeWidth = 2.6,
  });

  final ValueListenable<ContextUsageSnapshot?> usage;
  final bool loading;
  final Color color;

  /// Ring diameter. The input button uses 20; menu rows pass 18 so the
  /// indicator fits their leading-icon slot.
  final double size;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ContextUsageSnapshot?>(
      valueListenable: usage,
      builder: (context, snapshot, _) => Center(
        // The slot's tight 24px constraints would otherwise stretch the ring.
        child: ContextUsageRing(
          ratio: snapshot?.ratio ?? 0.0,
          size: size,
          strokeWidth: strokeWidth,
          running: loading,
          trackColor: color.withValues(alpha: 0.12),
        ),
      ),
    );
  }
}

/// Public (not library-private) so widget tests can assert the animated value
/// through `CustomPaint.painter`.
class ContextUsageRingPainter extends CustomPainter {
  const ContextUsageRingPainter({
    required this.ratio,
    required this.color,
    required this.trackColor,
    required this.strokeWidth,
  });

  final double ratio;
  final Color color;
  final Color trackColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = (size.shortestSide - strokeWidth) / 2;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: radius,
    );

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = trackColor;
    canvas.drawArc(rect, 0, 2 * math.pi, false, trackPaint);

    if (ratio <= 0) return;
    final sweep = 2 * math.pi * ratio.clamp(0.0, 1.0).toDouble();
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = color;
    // Start at 12 o'clock.
    canvas.drawArc(rect, -math.pi / 2, sweep, false, paint);
  }

  @override
  bool shouldRepaint(ContextUsageRingPainter oldDelegate) =>
      oldDelegate.ratio != ratio ||
      oldDelegate.color != color ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.strokeWidth != strokeWidth;
}

/// Context menu/sheet usage header: localized title, horizontal usage bar,
/// and a bottom row with compact `used / max` text plus the percentage pill.
/// The ring remains exclusive to the input-bar button and overflow row icons.
/// When the window is unknown the denominator renders as `...` and the
/// percentage pill is hidden; only an absent snapshot collapses the header.
class ContextUsageMenuHeader extends StatelessWidget {
  const ContextUsageMenuHeader({
    super.key,
    required this.listenable,
    this.padding = const EdgeInsets.fromLTRB(12, 10, 12, 11),
    this.showDivider = false,
    this.running = false,
    this.runningListenable,
    this.conversationCost,
  });

  final ValueListenable<ContextUsageSnapshot?> listenable;
  final EdgeInsets padding;

  /// Hairline divider rendered below the row — only when content is shown,
  /// so a collapsed header never leaves a stray divider behind.
  final bool showDivider;

  /// Pulsing bar fill while a response is streaming.
  final bool running;

  /// Live override for [running]. The desktop anchored menu captures its
  /// header widget when the dialog opens, so a plain bool would freeze the
  /// pulse at the open-time value; the notifier keeps it in sync.
  final ValueListenable<bool>? runningListenable;

  /// Whole-conversation cost summary (derived). Null/absent hides the cost
  /// block entirely (no `$0` placeholder).
  final ValueListenable<ConversationCostSummary?>? conversationCost;

  @override
  Widget build(BuildContext context) {
    final runningListenable = this.runningListenable;
    Widget buildWithRunning(bool running) {
      return ValueListenableBuilder<ContextUsageSnapshot?>(
        valueListenable: listenable,
        builder: (context, snapshot, _) {
          if (snapshot == null) return const SizedBox.shrink();
          final costListenable = conversationCost;
          if (costListenable == null) {
            return _buildHeaderContent(context, snapshot, running, null);
          }
          return ValueListenableBuilder<ConversationCostSummary?>(
            valueListenable: costListenable,
            builder: (context, cost, _) =>
                _buildHeaderContent(context, snapshot, running, cost),
          );
        },
      );
    }

    if (runningListenable == null) return buildWithRunning(running);
    return ValueListenableBuilder<bool>(
      valueListenable: runningListenable,
      builder: (context, running, _) => buildWithRunning(running),
    );
  }

  Widget _buildHeaderContent(
    BuildContext context,
    ContextUsageSnapshot snapshot,
    bool running,
    ConversationCostSummary? cost,
  ) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final hasWindow = snapshot.hasWindow;
    // Same three-band palette as the bar: orange at 70–89%, error at 90%+.
    final accent = contextUsageColorForRatio(context, snapshot.ratio);
    final maxLabel = hasWindow ? compactTokenText(snapshot.maxTokens!) : '...';
    final muted = cs.onSurface.withValues(alpha: 0.52);
    final costSection = _buildCostSection(context, l10n, cost);
    return Padding(
      padding: padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 19),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                l10n.contextUsageTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: AppFontWeights.semibold,
                  color: cs.onSurface,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          ContextUsageBar(
            ratio: snapshot.ratio,
            running: running,
            trackColor: cs.onSurface.withValues(alpha: 0.10),
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 21),
            child: Row(
              children: [
                // Expanded takes all of the row's free width so the label
                // is never ellipsized on narrow menus — a Spacer flex
                // sibling would split the width with the label instead.
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: compactTokenText(snapshot.usedTokens),
                          style: TextStyle(
                            color: cs.onSurface,
                            fontWeight: AppFontWeights.semibold,
                          ),
                        ),
                        TextSpan(
                          text: ' / $maxLabel',
                          style: TextStyle(
                            color: muted,
                            fontWeight: AppFontWeights.medium,
                          ),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: cs.onSurface,
                      decoration: TextDecoration.none,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                // No denominator → no percentage. The row still shows
                // the measured usage on the left while the window is
                // unknown.
                if (hasWindow) ...[
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      snapshot.displayPercentText,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: AppFontWeights.semibold,
                        color: accent,
                        decoration: TextDecoration.none,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (costSection != null) costSection,
          if (showDivider)
            Divider(
              height: 1,
              thickness: 1,
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.white.withValues(alpha: 0.08)
                  : cs.outlineVariant.withValues(alpha: 0.2),
            ),
        ],
      ),
    );
  }

  Widget? _buildCostSection(
    BuildContext context,
    AppLocalizations l10n,
    ConversationCostSummary? cost,
  ) {
    if (cost == null) return null;
    final cs = Theme.of(context).colorScheme;
    final muted = cs.onSurface.withValues(alpha: 0.55);
    final hasUsdPriced = cost.hasUsdPricedMessages;
    final hasUnknown = cost.hasUnknown;
    final hasByok = cost.hasByok;
    final hasGo = cost.hasGo;
    final unknownCount = cost.unknownCount + cost.unpricedCount;
    final sublines = <String>[];
    String label;
    String value;

    if (hasUnknown || hasByok) {
      label = l10n.contextCostPartial;
      if (hasUsdPriced) {
        final amount =
            '${cost.hasEstimate ? '≈' : ''}${formatUsd(cost.knownUsd) ?? r'$0'}';
        value = l10n.contextCostPartialKnown(amount);
      } else {
        value = l10n.contextCostUnknown;
      }
      if (unknownCount > 0) {
        sublines.add(l10n.contextCostUnknownCount(unknownCount));
      }
      if (hasByok) {
        sublines.add(
          l10n.contextCostByokFee(formatUsd(cost.byokFeeUsd) ?? r'$0'),
        );
      }
      if (cost.hasEstimate && cost.actualCount > 0 && hasUsdPriced) {
        sublines.add(
          l10n.contextCostActualBreakdown(
            formatUsd(cost.actualUsd) ?? r'$0',
            formatUsd(cost.estimatedUsd) ?? r'$0',
          ),
        );
      }
      if (hasGo) {
        sublines.add(
          cost.goAllowanceCount > 0
              ? l10n.contextCostGoAllowance(
                  formatUsd(cost.goAllowanceUsd) ?? r'$0',
                )
              : '${l10n.messageUsageListCost} ${formatUsd(cost.goListUsd) ?? r'$0'}',
        );
      }
    } else if (cost.hasEstimate) {
      label = l10n.contextCostEstimated;
      value = '≈${formatUsd(cost.knownUsd) ?? r'$0'}';
      if (cost.actualCount > 0) {
        sublines.add(
          l10n.contextCostActualBreakdown(
            formatUsd(cost.actualUsd) ?? r'$0',
            formatUsd(cost.estimatedUsd) ?? r'$0',
          ),
        );
      }
      if (hasGo) {
        sublines.add(
          cost.goAllowanceCount > 0
              ? l10n.contextCostGoAllowance(
                  formatUsd(cost.goAllowanceUsd) ?? r'$0',
                )
              : '${l10n.messageUsageListCost} ${formatUsd(cost.goListUsd) ?? r'$0'}',
        );
      }
    } else if (hasUsdPriced) {
      label = l10n.contextCostTotal;
      value = formatUsd(cost.knownUsd) ?? r'$0';
      if (hasGo) {
        sublines.add(
          cost.goAllowanceCount > 0
              ? l10n.contextCostGoAllowance(
                  formatUsd(cost.goAllowanceUsd) ?? r'$0',
                )
              : '${l10n.messageUsageListCost} ${formatUsd(cost.goListUsd) ?? r'$0'}',
        );
      }
    } else if (hasGo) {
      if (cost.goAllowanceCount > 0) {
        label = l10n.messageUsageAllowance;
        value = formatUsd(cost.goAllowanceUsd) ?? r'$0';
      } else {
        label = l10n.messageUsageListCost;
        value = formatUsd(cost.goListUsd) ?? r'$0';
      }
    } else {
      return null;
    }

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: AppFontWeights.semibold,
                    color: cs.onSurface,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
              if (value.isNotEmpty) ...[
                const SizedBox(width: 10),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: AppFontWeights.semibold,
                    color: cs.onSurface,
                    decoration: TextDecoration.none,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          ),
          for (final line in sublines)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                line,
                style: TextStyle(
                  fontSize: 11.5,
                  color: muted,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
