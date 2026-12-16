import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/services/sketch/sketch_document.dart';
import '../../../l10n/app_localizations.dart';

Future<String?> showSketchTextDialog(
  BuildContext context, {
  String initialText = '',
}) {
  return showDialog<String>(
    context: context,
    builder: (ctx) => SketchTextDialog(initialText: initialText),
  );
}

class SketchTextDialog extends StatefulWidget {
  const SketchTextDialog({super.key, this.initialText = ''});

  final String initialText;

  @override
  State<SketchTextDialog> createState() => _SketchTextDialogState();
}

class _SketchTextDialogState extends State<SketchTextDialog> {
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  bool get _isComposingActive {
    final composing = _controller.value.composing;
    return composing.isValid && !composing.isCollapsed;
  }

  void _submit() {
    if (_isComposingActive) return;
    Navigator.of(context).pop(_controller.text);
  }

  void _cancelByEscape() {
    // Let the IME finish/cancel composition first on Windows.
    if (_isComposingActive) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isMac = defaultTargetPlatform == TargetPlatform.macOS;
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): _cancelByEscape,
        SingleActivator(LogicalKeyboardKey.enter, control: !isMac, meta: isMac):
            _submit,
        SingleActivator(
          LogicalKeyboardKey.numpadEnter,
          control: !isMac,
          meta: isMac,
        ): _submit,
      },
      child: AlertDialog(
        title: Text(l10n.sketchToolText),
        content: TextField(
          controller: _controller,
          focusNode: _focusNode,
          autofocus: true,
          maxLength: SketchLimits.maxTextLength,
          maxLines: 5,
          minLines: 1,
          decoration: InputDecoration(hintText: l10n.sketchTextHint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.sketchCancel),
          ),
          FilledButton(onPressed: _submit, child: Text(l10n.sketchTextConfirm)),
        ],
      ),
    );
  }
}
