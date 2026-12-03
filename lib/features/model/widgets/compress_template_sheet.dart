import 'package:flutter/material.dart';

import '../../../core/services/chat/compression/compression_prompts.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';

/// Editor for the optional manual-compression prompt override.
///
/// The field is never blank: it starts from the selected built-in template.
/// Saving untouched built-in text clears the override so the app keeps using
/// the shared built-in prompts.
class CompressTemplateSheet extends StatefulWidget {
  const CompressTemplateSheet({
    super.key,
    required this.initialCustomTemplate,
    required this.initialTemplateId,
    required this.onSave,
    required this.onReset,
  });

  final String initialCustomTemplate;
  final String? initialTemplateId;
  final Future<void> Function(String customTemplate, String? templateId) onSave;
  final Future<void> Function() onReset;

  @override
  State<CompressTemplateSheet> createState() => _CompressTemplateSheetState();
}

class _CompressTemplateSheetState extends State<CompressTemplateSheet> {
  late final TextEditingController _controller;
  late final bool _initialTemplateWasAuto;
  late String _templateId;
  bool _templateTouched = false;

  @override
  void initState() {
    super.initState();
    _initialTemplateWasAuto = !kCompressionTemplateIds.contains(
      widget.initialTemplateId,
    );
    _templateId = _initialTemplateWasAuto
        ? kCompressionTemplateGeneral
        : widget.initialTemplateId!;
    final custom = widget.initialCustomTemplate.trim();
    _controller = TextEditingController(
      text: custom.isEmpty ? _builtInText(_templateId) : custom,
    );
  }

  String _builtInText(String templateId) =>
      builtInCompressionTemplateText(templateId).trim();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _contentIsBuiltInOrEmpty {
    final text = _controller.text.trim();
    return text.isEmpty || builtInCompressionTemplateIdForText(text) != null;
  }

  Future<void> _selectTemplate(String templateId) async {
    if (templateId == _templateId) {
      // Tapping the highlighted template while the stored preference is
      // automatic is an explicit request to pin that template.
      if (_initialTemplateWasAuto && !_templateTouched) {
        setState(() => _templateTouched = true);
      }
      return;
    }
    if (!_contentIsBuiltInOrEmpty) {
      final l10n = AppLocalizations.of(context)!;
      final replace = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l10n.defaultModelPageCompressReplaceTemplateTitle),
          content: Text(l10n.defaultModelPageCompressReplaceTemplateBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.homePageCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.defaultModelPageCompressReplaceTemplateConfirm),
            ),
          ],
        ),
      );
      if (replace != true || !mounted) return;
    }
    setState(() {
      _templateId = templateId;
      _templateTouched = true;
      _setEditorText(_builtInText(templateId));
    });
  }

  void _setEditorText(String text) {
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  Future<void> _reset() async {
    await widget.onReset();
    if (!mounted) return;
    setState(() {
      _setEditorText(_builtInText(_templateId));
    });
  }

  Future<void> _save() async {
    final text = _controller.text.trim();
    final builtInId = builtInCompressionTemplateIdForText(text);
    // Opening the sheet and saving untouched text must not silently turn the
    // automatic recommendation into a pinned `general` preference.
    final preserveAuto = _initialTemplateWasAuto && !_templateTouched;
    final templateId = preserveAuto ? null : (builtInId ?? _templateId);
    await widget.onSave(builtInId == null ? text : '', templateId);
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fillColor = isDark ? Colors.white10 : const Color(0xFFF2F3F5);

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 12,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: cs.onSurface.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.settingsCompressCustomTemplateTitle,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.settingsCompressCustomTemplateDesc,
              style: TextStyle(
                fontSize: 12,
                height: 1.35,
                color: cs.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              l10n.defaultModelPageCompressBaseTemplate,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: cs.onSurface.withValues(alpha: 0.72),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _CompressTemplateChoice(
                    label: l10n.compressContextTemplateGeneral,
                    selected: _templateId == kCompressionTemplateGeneral,
                    onTap: () => _selectTemplate(kCompressionTemplateGeneral),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _CompressTemplateChoice(
                    label: l10n.compressContextTemplateCodeAgent,
                    selected: _templateId == kCompressionTemplateCodeAgent,
                    onTap: () => _selectTemplate(kCompressionTemplateCodeAgent),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              minLines: 10,
              maxLines: 16,
              decoration: InputDecoration(
                hintText: l10n.defaultModelPageCompressPromptHint,
                filled: true,
                fillColor: fillColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: cs.outlineVariant.withValues(alpha: 0.4),
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: cs.outlineVariant.withValues(alpha: 0.4),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: cs.primary.withValues(alpha: 0.5),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton(
                  onPressed: () async {
                    await _reset();
                  },
                  child: Text(l10n.defaultModelPageResetDefault),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: () async {
                    await _save();
                  },
                  child: Text(l10n.defaultModelPageSave),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              l10n.defaultModelPageCompressVars(
                '{source_material}',
                '{locale}',
              ),
              style: TextStyle(
                color: cs.onSurface.withValues(alpha: 0.6),
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompressTemplateChoice extends StatelessWidget {
  const _CompressTemplateChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: selected
              ? cs.primary.withValues(alpha: 0.12)
              : cs.onSurface.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? cs.primary.withValues(alpha: 0.6)
                : cs.outlineVariant.withValues(alpha: 0.4),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              selected ? Lucide.Check : Lucide.ListTree,
              size: 15,
              color: selected
                  ? cs.primary
                  : cs.onSurface.withValues(alpha: 0.55),
            ),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected
                      ? cs.primary
                      : cs.onSurface.withValues(alpha: 0.78),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
