import 'package:flutter/material.dart';

import '../../core/services/haptics.dart';
import '../../icons/lucide_adapter.dart';
import '../../l10n/app_localizations.dart';
import '../animations/widgets.dart';

/// Password prompt for encrypted backups.
///
/// Export sets [confirmPassword] and enforces the minimum length, because it
/// creates a new password; empty submissions are rejected there too, since the
/// encryption toggle on the backup page owns the plaintext choice. Restore
/// sets [requirePassword] and must accept
/// whatever password produced the archive — including shorter passwords from
/// older builds or other clients — so the length rule does not apply there.
class BackupPasswordDialog extends StatefulWidget {
  const BackupPasswordDialog({
    super.key,
    required this.title,
    this.hint,
    this.errorText,
    this.confirmPassword = false,
    this.requirePassword = false,
  });

  final String title;
  final String? hint;
  final String? errorText;
  final bool confirmPassword;
  final bool requirePassword;

  @override
  State<BackupPasswordDialog> createState() => _BackupPasswordDialogState();
}

class _BackupPasswordDialogState extends State<BackupPasswordDialog> {
  late final TextEditingController _passwordCtrl;
  late final TextEditingController _confirmCtrl;
  bool _showPassword = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _passwordCtrl = TextEditingController();
    _confirmCtrl = TextEditingController();
    _error = widget.errorText;
  }

  @override
  void dispose() {
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final l10n = AppLocalizations.of(context)!;
    final password = _passwordCtrl.text;
    // Both modes reject an empty password: restoring needs it to decrypt, and
    // when creating a backup the encryption toggle on the backup page owns the
    // plaintext choice, so an empty submission must not silently produce a
    // plaintext backup while the user believes encryption is on.
    if (password.isEmpty &&
        (widget.requirePassword || widget.confirmPassword)) {
      setState(() => _error = l10n.backupPageEncryptionPasswordRequired);
      return;
    }
    if (widget.confirmPassword && password.isNotEmpty && password.length < 8) {
      setState(() => _error = l10n.backupPageEncryptionTooShort);
      return;
    }
    if (widget.confirmPassword && _confirmCtrl.text != password) {
      setState(() => _error = l10n.backupPageEncryptionMismatch);
      return;
    }
    Navigator.of(context).pop(password);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _passwordCtrl,
            obscureText: !_showPassword,
            autofocus: true,
            decoration: InputDecoration(
              labelText: l10n.backupPageEncryptionPassword,
              helperText: _error == null ? widget.hint : null,
              suffixIcon: BackupPasswordToggleButton(
                showPassword: _showPassword,
                onPressed: () => setState(() => _showPassword = !_showPassword),
              ),
            ),
            onSubmitted: (_) => _submit(),
          ),
          if (widget.confirmPassword) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _confirmCtrl,
              obscureText: !_showPassword,
              decoration: InputDecoration(
                labelText: l10n.backupPageEncryptionConfirm,
              ),
              onSubmitted: (_) => _submit(),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: TextStyle(fontSize: 12, color: cs.error)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.backupPageCancel),
        ),
        TextButton(onPressed: _submit, child: Text(l10n.backupPageOK)),
      ],
    );
  }
}

/// iOS-style password visibility toggle (no ripple).
class BackupPasswordToggleButton extends StatefulWidget {
  const BackupPasswordToggleButton({
    super.key,
    required this.showPassword,
    required this.onPressed,
  });

  final bool showPassword;
  final VoidCallback onPressed;

  @override
  State<BackupPasswordToggleButton> createState() =>
      _BackupPasswordToggleButtonState();
}

class _BackupPasswordToggleButtonState
    extends State<BackupPasswordToggleButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = _pressed
        ? cs.onSurface.withOpacity(0.5)
        : cs.onSurface.withOpacity(0.7);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: () {
        Haptics.light();
        widget.onPressed();
      },
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: AnimatedIconSwap(
          child: Icon(
            widget.showPassword ? Lucide.EyeOff : Lucide.Eye,
            key: ValueKey(widget.showPassword ? 'hide' : 'show'),
            size: 20,
            color: color,
          ),
        ),
      ),
    );
  }
}
