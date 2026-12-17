import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../controllers/sketch_editor_controller.dart';
import '../models/sketch_tool.dart';

/// Floating color panel shown over the bottom of the canvas while the custom
/// swatch is selected. Mirrors rikkahub's SketchColorPicker: three gradient
/// sliders (hue, saturation, value) that update the brush color live.
class SketchColorPicker extends StatefulWidget {
  const SketchColorPicker({super.key, required this.controller});

  final SketchEditorController controller;

  @override
  State<SketchColorPicker> createState() => _SketchColorPickerState();
}

class _SketchColorPickerState extends State<SketchColorPicker> {
  late double _hue;
  late double _saturation;
  late double _value;

  @override
  void initState() {
    super.initState();
    final initial = HSVColor.fromColor(
      Color(widget.controller.customColor ?? SketchPalette.defaultCustomColor),
    );
    _hue = initial.hue;
    _saturation = initial.saturation;
    _value = initial.value;
  }

  Color get _color => HSVColor.fromAHSV(
    1,
    _hue.clamp(0.0, 360.0).toDouble(),
    _saturation.clamp(0.0, 1.0).toDouble(),
    _value.clamp(0.0, 1.0).toDouble(),
  ).toColor();

  void _update(double hue, double saturation, double value) {
    setState(() {
      _hue = hue;
      _saturation = saturation;
      _value = value;
    });
    widget.controller.useCustomColor(_color.toARGB32() | 0xFF000000);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = _color;
    return Material(
      elevation: 4,
      color: cs.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ColorSlider(
              key: const ValueKey<String>('sketch-color-hue'),
              value: _hue,
              min: 0,
              max: 360,
              trackColors: SketchPalette.hueColors,
              thumbColor: HSVColor.fromAHSV(1, _hue, 1, 1).toColor(),
              onChanged: (v) => _update(v, _saturation, _value),
            ),
            _ColorSlider(
              key: const ValueKey<String>('sketch-color-saturation'),
              value: _saturation,
              min: 0,
              max: 1,
              trackColors: [
                HSVColor.fromAHSV(1, _hue, 0, _value).toColor(),
                HSVColor.fromAHSV(1, _hue, 1, _value).toColor(),
              ],
              thumbColor: color,
              onChanged: (v) => _update(_hue, v, _value),
            ),
            _ColorSlider(
              key: const ValueKey<String>('sketch-color-value'),
              value: _value,
              min: 0,
              max: 1,
              trackColors: [
                Colors.black,
                HSVColor.fromAHSV(1, _hue, _saturation, 1).toColor(),
              ],
              thumbColor: color,
              onChanged: (v) => _update(_hue, _saturation, v),
            ),
          ],
        ),
      ),
    );
  }
}

class _ColorSlider extends StatelessWidget {
  const _ColorSlider({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.trackColors,
    required this.thumbColor,
    required this.onChanged,
  });

  final double value;
  final double min;
  final double max;
  final List<Color> trackColors;
  final Color thumbColor;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final span = max - min;
    final fraction = span <= 0
        ? 0.0
        : ((value - min) / span).clamp(0.0, 1.0).toDouble();
    return Semantics(
      slider: true,
      value: '${(fraction * 100).round()}%',
      child: SizedBox(
        height: 40,
        child: LayoutBuilder(
          builder: (context, constraints) {
            const inset = 14.0;
            final width = constraints.maxWidth;
            final trackSpan = math.max(1.0, width - inset * 2);
            void update(double dx) {
              final f = ((dx - inset) / trackSpan).clamp(0.0, 1.0).toDouble();
              onChanged(min + f * span);
            }

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (details) => update(details.localPosition.dx),
              onHorizontalDragStart: (details) =>
                  update(details.localPosition.dx),
              onHorizontalDragUpdate: (details) =>
                  update(details.localPosition.dx),
              child: CustomPaint(
                size: Size(width, 40),
                painter: _ColorSliderPainter(
                  fraction: fraction,
                  trackColors: trackColors,
                  thumbColor: thumbColor,
                  outlineColor: cs.outlineVariant,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ColorSliderPainter extends CustomPainter {
  const _ColorSliderPainter({
    required this.fraction,
    required this.trackColors,
    required this.thumbColor,
    required this.outlineColor,
  });

  final double fraction;
  final List<Color> trackColors;
  final Color thumbColor;
  final Color outlineColor;

  static const double _inset = 14.0;
  static const double _trackHeight = 16.0;
  static const double _thumbRadius = 14.0;

  @override
  void paint(Canvas canvas, Size size) {
    final startX = _inset;
    final endX = math.max(startX + 1.0, size.width - _inset);
    final trackRect = Rect.fromLTWH(
      startX - _trackHeight / 2,
      size.height / 2 - _trackHeight / 2,
      (endX - startX) + _trackHeight,
      _trackHeight,
    );
    final shader = LinearGradient(
      colors: trackColors,
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
    ).createShader(Rect.fromLTRB(startX, 0, endX, size.height));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        trackRect,
        const Radius.circular(_trackHeight / 2),
      ),
      Paint()..shader = shader,
    );
    final thumbX = startX + fraction * (endX - startX);
    final center = Offset(thumbX, size.height / 2);
    canvas.drawCircle(center, _thumbRadius, Paint()..color = Colors.white);
    canvas.drawCircle(
      center,
      _thumbRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = outlineColor,
    );
    canvas.drawCircle(center, _thumbRadius - 3, Paint()..color = thumbColor);
  }

  @override
  bool shouldRepaint(covariant _ColorSliderPainter oldDelegate) {
    return oldDelegate.fraction != fraction ||
        oldDelegate.thumbColor != thumbColor ||
        oldDelegate.outlineColor != outlineColor ||
        !listEquals(oldDelegate.trackColors, trackColors);
  }
}
