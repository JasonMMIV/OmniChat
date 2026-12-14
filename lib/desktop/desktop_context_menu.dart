import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'dart:math' as math;
import 'dart:ui' as ui;

import '../shared/widgets/ios_tactile.dart';
import '../core/services/haptics.dart';

/// Simple anchored context menu for desktop.
/// Shows a Material menu near the cursor or an anchor widget with a subtle animation.
class DesktopContextMenuItem {
  final IconData? icon;
  final String? svgAsset;

  /// Optional custom leading widget (e.g. the context usage ring). When set,
  /// renderers prefer it over [icon]/[svgAsset] and pass in the row's
  /// foreground color so stateful indicators keep their own palette.
  ///
  /// Opt-in renderers give it an 18px leading slot (anchored context menu,
  /// bottom tools sheet), so keep the builder content within 18px.
  final Widget Function(Color color)? iconBuilder;
  final String label;
  final VoidCallback? onTap;
  final bool danger;

  const DesktopContextMenuItem({
    this.icon,
    this.svgAsset,
    this.iconBuilder,
    required this.label,
    this.onTap,
    this.danger = false,
  });
}

/// Show a context menu at the given global offset (e.g. from a right-click pointer position).
Future<void> showDesktopContextMenuAt(
  BuildContext context, {
  required Offset globalPosition,
  required List<DesktopContextMenuItem> items,
  Widget? header,
  double headerHeight = 0,
  double? minMenuWidth,
}) async {
  final overlay = Overlay.of(context);
  final overlayBox = overlay.context.findRenderObject() as RenderBox?;
  if (overlayBox == null) return;

  final cs = Theme.of(context).colorScheme;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  const double gap = 8; // offset from cursor

  await showGeneralDialog<void>(
    context: context,
    barrierLabel: 'context-menu',
    barrierDismissible: true,
    barrierColor: Colors.black.withOpacity(0.06),
    pageBuilder: (ctx, _, __) {
      // Measure inside the dialog so the estimate uses the same text style
      // and text scale as the rendered menu (system scale included).
      const double defaultMinMenuWidth = 160;
      const double maxMenuWidth = 360;
      final double effectiveMinWidth = math.max(
        defaultMinMenuWidth,
        minMenuWidth ?? 0,
      );
      final double menuWidth = _estimateMenuWidth(
        ctx,
        items,
        effectiveMinWidth,
        maxMenuWidth,
      );
      final screen = overlayBox.size;
      final double menuMaxHeight = screen.height * 0.5; // scroll if exceeds
      final double headerExtra = header != null
          ? (headerHeight > 0 ? headerHeight : 56.0)
          : 0.0;
      final double estMenuHeight = (items.length * 44.0 + headerExtra).clamp(
        44.0,
        menuMaxHeight,
      );
      final padding = MediaQuery.of(ctx).padding;
      final minX = padding.left + 8;
      final maxX = screen.width - padding.right - menuWidth - 8;
      final minY = padding.top + 8;
      final maxY = screen.height - padding.bottom - estMenuHeight - 8;

      final local = overlayBox.globalToLocal(globalPosition);
      double x = (local.dx + gap).clamp(minX, maxX);
      // Decide above/below based on available space
      final availableBelow = screen.height - padding.bottom - local.dy - 8;
      final availableAbove = local.dy - padding.top - 8;
      final placeAbove =
          availableBelow < estMenuHeight && availableAbove > availableBelow;
      double y = placeAbove
          ? (local.dy - gap - estMenuHeight).clamp(minY, maxY)
          : (local.dy + gap).clamp(minY, maxY);

      return Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            Positioned(
              left: x,
              top: y,
              child: _AnimatedFade(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: menuWidth,
                    maxWidth: menuWidth,
                  ),
                  child: IntrinsicWidth(
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: isDark
                                ? Colors.white.withOpacity(0.08)
                                : cs.outlineVariant.withOpacity(0.2),
                            width: 1,
                          ),
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: BackdropFilter(
                          filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF1C1C1E).withOpacity(0.66)
                                  : Colors.white.withOpacity(0.66),
                            ),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxHeight: menuMaxHeight,
                              ),
                              child: SingleChildScrollView(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (header != null) header!,
                                    for (final it in items)
                                      _GlassMenuItem(
                                        icon: it.icon,
                                        svgAsset: it.svgAsset,
                                        iconBuilder: it.iconBuilder,
                                        label: it.label,
                                        danger: it.danger,
                                        onTap: () {
                                          Navigator.of(ctx).pop();
                                          it.onTap?.call();
                                        },
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

double _estimateMenuWidth(
  BuildContext context,
  List<DesktopContextMenuItem> items,
  double minW,
  double maxW,
) {
  // Base paddings: 12 left/right; icon 18 + spacing 10 if present; plus a
  // small slack for subpixel rounding. Use the same text style and text scale
  // as the rendered menu so labels stay on one line under system text scaling
  // (e.g. Windows 125% / 150%).
  double maxText = 0;
  final baseStyle = Theme.of(context).textTheme.bodyMedium ?? const TextStyle();
  final textStyle = baseStyle.copyWith(
    fontSize: 14.5,
    color: Theme.of(context).colorScheme.onSurface,
    decoration: TextDecoration.none,
  );
  final textScaler = MediaQuery.textScalerOf(context);
  for (final it in items) {
    final tp = TextPainter(
      text: TextSpan(text: it.label, style: textStyle),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      textScaler: textScaler,
    )..layout(maxWidth: maxW);
    double width = 12 /*left*/ + tp.width + 12 /*right*/ + 4 /*slack*/;
    if (it.icon != null || it.svgAsset != null || it.iconBuilder != null) {
      width += 18 /*icon*/ + 10 /*gap*/;
    }
    if (width > maxText) maxText = width;
  }
  return maxText.clamp(minW, maxW);
}

/// Show a menu anchored to a widget key (appears above/below the widget depending on space).
Future<void> showDesktopAnchoredMenu(
  BuildContext context, {
  required GlobalKey anchorKey,
  required List<DesktopContextMenuItem> items,
  Offset offset = Offset.zero,
  Widget? header,
  double headerHeight = 0,
  double? minMenuWidth,
}) async {
  final rb = anchorKey.currentContext?.findRenderObject() as RenderBox?;
  if (rb == null) return;
  final topLeft = rb.localToGlobal(Offset.zero);
  final size = rb.size;
  // Center the menu horizontally under the avatar (neutralize internal gap)
  const double defaultMinMenuWidth = 160;
  const double maxMenuWidth = 360;
  const double gap = 8; // should match showDesktopContextMenuAt gap
  final double effectiveMinWidth = math.max(
    defaultMinMenuWidth,
    minMenuWidth ?? 0,
  );
  final double menuWidth = _estimateMenuWidth(
    context,
    items,
    effectiveMinWidth,
    maxMenuWidth,
  );
  final anchorBottomCenter = topLeft + Offset(size.width / 2, size.height);
  final adjusted = anchorBottomCenter - Offset(menuWidth / 2 + gap, 0);
  await showDesktopContextMenuAt(
    context,
    globalPosition: adjusted + offset,
    items: items,
    header: header,
    headerHeight: headerHeight,
    minMenuWidth: minMenuWidth,
  );
}

class _AnimatedFade extends StatefulWidget {
  const _AnimatedFade({required this.child});
  final Widget child;
  @override
  State<_AnimatedFade> createState() => _AnimatedFadeState();
}

class _AnimatedFadeState extends State<_AnimatedFade> {
  double _opacity = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _opacity = 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOutCubic,
      opacity: _opacity,
      child: widget.child,
    );
  }
}

class _GlassMenuItem extends StatefulWidget {
  const _GlassMenuItem({
    this.icon,
    this.svgAsset,
    this.iconBuilder,
    required this.label,
    this.onTap,
    this.danger = false,
  });
  final IconData? icon;
  final String? svgAsset;
  final Widget Function(Color color)? iconBuilder;
  final String label;
  final VoidCallback? onTap;
  final bool danger;

  @override
  State<_GlassMenuItem> createState() => _GlassMenuItemState();
}

class _GlassMenuItemState extends State<_GlassMenuItem> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = widget.danger ? Colors.red.shade600 : cs.onSurface;
    final ic = widget.danger
        ? Colors.red.shade600
        : cs.onSurface.withOpacity(0.9);
    final bg = _hover
        ? (isDark
              ? Colors.white.withOpacity(0.08)
              : Colors.black.withOpacity(0.05))
        : Colors.transparent;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: SystemMouseCursors.click,
      child: IosCardPress(
        borderRadius: BorderRadius.zero,
        baseColor: Colors.transparent,
        onTap: () {
          try {
            Haptics.light();
          } catch (_) {}
          widget.onTap?.call();
        },
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(color: bg),
          child: Row(
            children: [
              if (widget.iconBuilder != null) ...[
                SizedBox(width: 18, height: 18, child: widget.iconBuilder!(ic)),
                const SizedBox(width: 10),
              ] else if (widget.icon != null || widget.svgAsset != null) ...[
                if (widget.icon != null)
                  Icon(widget.icon, size: 18, color: ic)
                else
                  SvgPicture.asset(
                    widget.svgAsset!,
                    width: 18,
                    height: 18,
                    colorFilter: ColorFilter.mode(ic, BlendMode.srcIn),
                  ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  widget.label,
                  style: TextStyle(
                    fontSize: 14.5,
                    color: fg,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
