import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';

Future<int?> showSketchColorPicker(
  BuildContext context, {
  required int initialColor,
}) {
  return showDialog<int>(
    context: context,
    builder: (_) => SketchColorPickerDialog(initialColor: initialColor),
  );
}

class SketchColorPickerDialog extends StatefulWidget {
  const SketchColorPickerDialog({super.key, required this.initialColor});

  final int initialColor;

  @override
  State<SketchColorPickerDialog> createState() =>
      _SketchColorPickerDialogState();
}

class _SketchColorPickerDialogState extends State<SketchColorPickerDialog> {
  late HSVColor _hsv;

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(Color(widget.initialColor));
  }

  int get _rgb => _hsv.toColor().toARGB32() | 0xFF000000;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(l10n.sketchCustomColor),
      content: SizedBox(
        width: 280,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Color(_rgb),
                shape: BoxShape.circle,
                border: Border.all(color: cs.outline.withValues(alpha: 0.3)),
              ),
            ),
            const SizedBox(height: 12),
            _slider(
              label: 'H',
              value: _hsv.hue,
              min: 0,
              max: 360,
              onChanged: (v) => setState(() => _hsv = _hsv.withHue(v)),
            ),
            _slider(
              label: 'S',
              value: _hsv.saturation,
              min: 0,
              max: 1,
              onChanged: (v) => setState(() => _hsv = _hsv.withSaturation(v)),
            ),
            _slider(
              label: 'V',
              value: _hsv.value,
              min: 0,
              max: 1,
              onChanged: (v) => setState(() => _hsv = _hsv.withValue(v)),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.sketchCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_rgb),
          child: Text(l10n.sketchTextConfirm),
        ),
      ],
    );
  }

  Widget _slider({
    required String label,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    return Row(
      children: [
        SizedBox(width: 16, child: Text(label)),
        Expanded(
          child: Slider(value: value, min: min, max: max, onChanged: onChanged),
        ),
      ],
    );
  }
}
