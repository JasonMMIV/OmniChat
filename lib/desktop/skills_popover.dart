// Desktop anchored skills popover (PLAN_AGENT_SKILLS.md §8.4) — full-width
// floating rounded glass card anchored above the composer capsule (Option A).
// Each row: sparkles icon + skill name + description preview + scope badge.

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/models/skill.dart';
import '../icons/lucide_adapter.dart';
import '../l10n/app_localizations.dart';

Future<SkillDefinition?> showDesktopSkillsPopover(
  BuildContext context, {
  required GlobalKey anchorKey,
  required List<SkillDefinition> skills,
}) async {
  if (skills.isEmpty) return null;
  final overlay = Overlay.of(context);
  final keyContext = anchorKey.currentContext;
  if (keyContext == null) return null;

  final box = keyContext.findRenderObject() as RenderBox?;
  if (box == null || !box.hasSize) return null;
  final offset = box.localToGlobal(Offset.zero);
  final size = box.size;
  final anchorRect = Rect.fromLTWH(
    offset.dx,
    offset.dy,
    size.width,
    size.height,
  );

  final completer = Completer<SkillDefinition?>();
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (ctx) => _SkillsPopover(
      anchorRect: anchorRect,
      anchorWidth: size.width,
      skills: skills,
      onSelect: (s) {
        try {
          entry.remove();
        } catch (_) {}
        if (!completer.isCompleted) completer.complete(s);
      },
      onClose: () {
        try {
          entry.remove();
        } catch (_) {}
        if (!completer.isCompleted) completer.complete(null);
      },
    ),
  );
  overlay.insert(entry);
  return completer.future;
}

class _SkillsPopover extends StatefulWidget {
  const _SkillsPopover({
    required this.anchorRect,
    required this.anchorWidth,
    required this.skills,
    required this.onSelect,
    required this.onClose,
  });

  final Rect anchorRect;
  final double anchorWidth;
  final List<SkillDefinition> skills;
  final ValueChanged<SkillDefinition> onSelect;
  final VoidCallback onClose;

  @override
  State<_SkillsPopover> createState() => _SkillsPopoverState();
}

class _SkillsPopoverState extends State<_SkillsPopover>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeIn;
  Offset _offset = const Offset(0, 0.06);
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _fadeIn = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      setState(() => _offset = Offset.zero);
      try {
        await _controller.forward();
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    if (_closing) return;
    _closing = true;
    setState(() => _offset = const Offset(0, 0.06));
    try {
      await _controller.reverse();
    } catch (_) {}
    if (mounted) widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final screen = media.size;
    const double floatingGap = 8.0;
    final maxAllowedWidth = math.max(0.0, screen.width - 16.0);
    final width = widget.anchorWidth.clamp(0.0, maxAllowedWidth).toDouble();
    final maxLeft = math.max(8.0, screen.width - width - 8.0);
    final left =
        (widget.anchorRect.left + (widget.anchorRect.width - width) / 2)
            .clamp(8.0, maxLeft)
            .toDouble();
    final anchorTop = widget.anchorRect.top.clamp(0.0, screen.height).toDouble();
    final availableAbove =
        anchorTop - floatingGap - media.padding.top - 12.0;
    final maxHeight = math.min(420.0, math.max(120.0, availableAbove));

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: _close,
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: anchorTop,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: left,
                width: width,
                bottom: floatingGap,
                child: FadeTransition(
                  opacity: _fadeIn,
                  child: AnimatedSlide(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    offset: _offset,
                    child: _GlassPanel(
                      key: const ValueKey('desktop-skills-popover'),
                      borderRadius: const BorderRadius.all(
                        Radius.circular(14),
                      ),
                      child: _SkillList(
                        skills: widget.skills,
                        maxHeight: maxHeight,
                        onSelect: (s) {
                          if (_closing) return;
                          widget.onSelect(s);
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GlassPanel extends StatelessWidget {
  const _GlassPanel({super.key, required this.child, this.borderRadius});
  final Widget child;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final radius = borderRadius ?? const BorderRadius.all(Radius.circular(14));
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : cs.outline.withValues(alpha: 0.18);
    final shadowColor = Colors.black.withValues(alpha: isDark ? 0.28 : 0.08);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            blurRadius: 16,
            offset: Offset.zero,
            blurStyle: BlurStyle.outer,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: (isDark ? Colors.black : Colors.white).withValues(
                alpha: isDark ? 0.28 : 0.56,
              ),
              borderRadius: radius,
              border: Border.all(color: borderColor, width: 0.8),
            ),
            child: Material(type: MaterialType.transparency, child: child),
          ),
        ),
      ),
    );
  }
}

class _SkillList extends StatelessWidget {
  const _SkillList({
    required this.skills,
    required this.maxHeight,
    required this.onSelect,
  });
  final List<SkillDefinition> skills;
  final double maxHeight;
  final ValueChanged<SkillDefinition> onSelect;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        shrinkWrap: true,
        itemCount: skills.length,
        itemBuilder: (context, index) {
          final s = skills[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 1),
            child: _SkillRow(skill: s, onTap: () => onSelect(s)),
          );
        },
      ),
    );
  }
}

class _SkillRow extends StatefulWidget {
  const _SkillRow({required this.skill, required this.onTap});
  final SkillDefinition skill;
  final VoidCallback onTap;

  @override
  State<_SkillRow> createState() => _SkillRowState();
}

class _SkillRowState extends State<_SkillRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final hoverBg = (isDark ? Colors.white : Colors.black).withValues(
      alpha: isDark ? 0.12 : 0.10,
    );
    final l10n = AppLocalizations.of(context)!;
    final scopeLabel = widget.skill.scope == SkillScope.project
        ? l10n.skillScopeProject
        : l10n.skillScopeGlobal;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: _hovered ? hoverBg : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxNameWidth = (constraints.maxWidth * 0.55).clamp(
                80.0,
                320.0,
              );
              return Row(
                children: [
                  Icon(
                    Lucide.WandSparkles,
                    size: 16,
                    color: cs.primary.withValues(alpha: 0.8),
                  ),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxNameWidth),
                    child: Text(
                      widget.skill.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.skill.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: cs.onSurface.withValues(alpha: 0.7),
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: cs.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      scopeLabel,
                      style: TextStyle(
                        fontSize: 10,
                        color: cs.primary.withValues(alpha: 0.85),
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
