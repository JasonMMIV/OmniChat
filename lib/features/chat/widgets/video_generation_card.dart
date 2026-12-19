import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/providers/settings_provider.dart';
import '../../../core/services/file/generated_video_store.dart';
import '../../../core/services/video/video_model_capabilities.dart';
import '../../../core/services/video/video_model_registry.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/ios_tactile.dart';
import '../../../shared/widgets/snackbar.dart';

/// Inline assistant-side card for one `video_generation` message part.
///
/// The card owns its elapsed-time timer so only active cards rebuild once a
/// second; the message list never rebuilds on a timer tick.
class VideoGenerationCard extends StatefulWidget {
  const VideoGenerationCard({
    super.key,
    required this.part,
    this.onCancel,
    this.onRetryDownload,
    this.onRegenerate,
    this.onDelete,
    this.onLoadPrompt,
    this.fileExists,
  });

  final VideoGenerationUIPart part;
  final VoidCallback? onCancel;
  final VoidCallback? onRetryDownload;
  final VoidCallback? onRegenerate;
  final VoidCallback? onDelete;
  final VoidCallback? onLoadPrompt;

  /// Test seam: overrides the local result-file existence check.
  @visibleForTesting
  final Future<bool> Function(String path)? fileExists;

  @override
  State<VideoGenerationCard> createState() => _VideoGenerationCardState();
}

class _VideoGenerationCardState extends State<VideoGenerationCard> {
  Timer? _ticker;
  DateTime _now = DateTime.now();
  bool? _fileExists;
  String? _checkedPath;
  bool _expanded = false;

  VideoGenerationUIPart get part => widget.part;

  @override
  void initState() {
    super.initState();
    _syncTicker();
    _checkFile();
  }

  @override
  void didUpdateWidget(covariant VideoGenerationCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.part.jobState != part.jobState) {
      _syncTicker();
    }
    if (oldWidget.part.resultPath != part.resultPath) {
      _checkedPath = null;
      _fileExists = null;
      _checkFile();
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _syncTicker() {
    if (!part.isTerminal) {
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _now = DateTime.now());
      });
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  Future<bool> _completedFileExists(String path) =>
      (widget.fileExists ?? GeneratedVideoStore.completedFileExists)(path);

  Future<void> _checkFile() async {
    final path = part.resultPath;
    if (part.jobState != VideoJobState.succeeded ||
        path == null ||
        path.isEmpty) {
      if (mounted) setState(() => _fileExists = false);
      return;
    }
    final exists = await _completedFileExists(path);
    if (!mounted) return;
    if (_checkedPath == path && _fileExists == exists) return;
    _checkedPath = path;
    setState(() => _fileExists = exists);
  }

  bool _isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  bool get _isDesktop =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  String _statusLabel(AppLocalizations l10n) {
    switch (part.jobState) {
      case VideoJobState.localQueued:
        return l10n.videoJobLocalQueued;
      case VideoJobState.submitting:
        return l10n.videoJobSubmitting;
      case VideoJobState.remoteQueued:
        return l10n.videoJobRemoteQueued;
      case VideoJobState.running:
        return l10n.videoJobGenerating;
      case VideoJobState.downloading:
        return l10n.videoJobDownloading;
      case VideoJobState.succeeded:
        return l10n.videoJobSucceeded;
      case VideoJobState.failed:
        return l10n.videoJobFailed;
      case VideoJobState.cancelled:
        return l10n.videoJobCancelled;
      case VideoJobState.interrupted:
        return l10n.videoJobInterrupted;
    }
  }

  String? _errorLabel(AppLocalizations l10n) {
    if (part.jobState == VideoJobState.cancelled) {
      return l10n.videoJobCancelled;
    }
    if (part.jobState == VideoJobState.interrupted) {
      final code = part.error?.code ?? '';
      if (code == 'restored_interrupted') {
        return l10n.videoErrorRestoredInterrupted;
      }
    }
    final code = part.error?.code ?? '';
    if (code.isEmpty) return null;
    final category = videoErrorCategoryForCode(code);
    if (code == 'video_model_unavailable' ||
        code == 'model_unavailable' ||
        category == VideoErrorCategory.modelUnavailable) {
      return l10n.videoModelUnavailable;
    }
    if (code == 'video_task_expired' ||
        category == VideoErrorCategory.expired) {
      return l10n.videoErrorTaskExpired;
    }
    switch (category) {
      case VideoErrorCategory.auth:
        return l10n.videoErrorAuth;
      case VideoErrorCategory.quota:
        return l10n.videoErrorQuota;
      case VideoErrorCategory.rateLimit:
        return l10n.videoErrorRateLimit;
      case VideoErrorCategory.invalidRequest:
      case VideoErrorCategory.moderation:
      case VideoErrorCategory.providerFailed:
      case VideoErrorCategory.timeout:
      case VideoErrorCategory.expired:
      case VideoErrorCategory.downloadBlocked:
      case VideoErrorCategory.tooLarge:
      case VideoErrorCategory.unsupportedFormat:
      case VideoErrorCategory.writeFailed:
      case VideoErrorCategory.cancelled:
      case VideoErrorCategory.interrupted:
      case VideoErrorCategory.modelUnavailable:
      case VideoErrorCategory.unknown:
        return l10n.videoErrorFailed;
    }
  }

  String _modelLabel() {
    final name = part.modelName?.trim();
    if (name != null && name.isNotEmpty) return name;
    return part.modelId;
  }

  String _ratioLabel(AppLocalizations l10n) {
    final ratio = part.options.aspectRatio;
    if (ratio == null ||
        ratio.isEmpty ||
        ratio == 'auto' ||
        ratio == 'adaptive') {
      return l10n.videoOptionAuto;
    }
    return ratio;
  }

  VideoModelCapabilities? _capabilities(BuildContext context) {
    try {
      final cfg = context.read<SettingsProvider>().getProviderConfig(
        part.providerKey,
      );
      return VideoModelRegistry.capabilitiesFor(cfg, part.modelId);
    } catch (_) {
      return null;
    }
  }

  String _modeLabel(AppLocalizations l10n, VideoModelCapabilities? caps) {
    final modes = part.options.mode;
    if (modes == 'frames' ||
        (modes.isEmpty &&
            caps != null &&
            !caps.supportsTextToVideo &&
            caps.requiresFirstFrame)) {
      return l10n.videoInputModeFrames;
    }
    if (modes == 'references') return l10n.videoInputModeReferences;
    return l10n.videoInputModeText;
  }

  String _formatBudget(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

  Future<void> _play() async {
    final l10n = AppLocalizations.of(context)!;
    final path = part.resultPath;
    if (path == null || !await _completedFileExists(path)) {
      if (mounted) setState(() => _fileExists = false);
      return;
    }
    try {
      final result = await OpenFilex.open(path);
      if (!mounted) return;
      if (result.type != ResultType.done) {
        showAppSnackBar(
          context,
          message: l10n.videoJobOpenFailed,
          type: NotificationType.error,
        );
      }
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        message: l10n.videoJobOpenFailed,
        type: NotificationType.error,
      );
    }
  }

  Future<void> _saveAs() async {
    final l10n = AppLocalizations.of(context)!;
    final path = part.resultPath;
    if (path == null || !await _completedFileExists(path)) {
      if (mounted) setState(() => _fileExists = false);
      return;
    }
    try {
      final savePath = await FilePicker.platform.saveFile(
        dialogTitle: l10n.videoSaveAs,
        fileName: p.basename(path),
        type: FileType.custom,
        allowedExtensions: const <String>['mp4'],
      );
      if (savePath == null) return;
      await File(savePath).parent.create(recursive: true);
      await File(path).copy(savePath);
      if (!mounted) return;
      showAppSnackBar(
        context,
        message: l10n.messageExportSheetExportedAs(p.basename(savePath)),
        type: NotificationType.success,
      );
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        message: l10n.videoJobOpenFailed,
        type: NotificationType.error,
      );
    }
  }

  Future<void> _showInFolder() async {
    final l10n = AppLocalizations.of(context)!;
    final path = part.resultPath;
    if (path == null || !await _completedFileExists(path)) {
      if (mounted) setState(() => _fileExists = false);
      return;
    }
    try {
      if (Platform.isWindows) {
        await Process.run('explorer', ['/select,', path.replaceAll('/', '\\')]);
      } else if (Platform.isMacOS) {
        await Process.run('open', ['-R', path]);
      } else if (Platform.isLinux) {
        await Process.run('xdg-open', [File(path).parent.path]);
      }
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        message: l10n.videoJobOpenFailed,
        type: NotificationType.error,
      );
    }
  }

  Future<void> _share() async {
    final path = part.resultPath;
    if (path == null || !await _completedFileExists(path)) {
      if (mounted) setState(() => _fileExists = false);
      return;
    }
    try {
      await Share.shareXFiles([XFile(path)], text: part.prompt);
    } catch (_) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      showAppSnackBar(
        context,
        message: l10n.videoJobOpenFailed,
        type: NotificationType.error,
      );
    }
  }

  Future<void> _copyPrompt() async {
    await Clipboard.setData(ClipboardData(text: part.prompt));
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    showAppSnackBar(
      context,
      message: l10n.chatMessageWidgetCopiedToClipboard,
      type: NotificationType.success,
    );
  }

  Future<void> _confirmRegenerate() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.videoJobRegenerate),
        content: Text(l10n.videoJobRegenerateCostHint),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.homePageCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.videoJobRegenerate),
          ),
        ],
      ),
    );
    if (confirmed == true) widget.onRegenerate?.call();
  }

  Future<void> _confirmDelete() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.videoJobDeleteTitle),
        content: Text(l10n.videoJobDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.homePageCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.videoJobDelete),
          ),
        ],
      ),
    );
    if (confirmed == true) widget.onDelete?.call();
  }

  Future<void> _showMoreActions() async {
    final l10n = AppLocalizations.of(context)!;
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Lucide.Copy, size: 18),
              title: Text(l10n.videoJobCopyPrompt),
              onTap: () {
                Navigator.pop(sheetContext);
                unawaited(_copyPrompt());
              },
            ),
            ListTile(
              enabled: widget.onLoadPrompt != null,
              leading: const Icon(Lucide.Pencil, size: 18),
              title: Text(l10n.videoLoadPrompt),
              onTap: widget.onLoadPrompt == null
                  ? null
                  : () {
                      Navigator.pop(sheetContext);
                      widget.onLoadPrompt?.call();
                    },
            ),
            ListTile(
              leading: const Icon(Lucide.RotateCcw, size: 18),
              title: Text(l10n.videoJobRegenerate),
              subtitle: Text(
                l10n.videoJobRegenerateCostHint,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () {
                Navigator.pop(sheetContext);
                unawaited(_confirmRegenerate());
              },
            ),
            ListTile(
              leading: Icon(
                Lucide.Trash,
                size: 18,
                color: Theme.of(sheetContext).colorScheme.error,
              ),
              title: Text(
                l10n.videoJobDelete,
                style: TextStyle(
                  color: Theme.of(sheetContext).colorScheme.error,
                ),
              ),
              onTap: () {
                Navigator.pop(sheetContext);
                unawaited(_confirmDelete());
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    bool danger = false,
  }) {
    final cs = Theme.of(context).colorScheme;
    final color = onTap == null
        ? cs.onSurface.withOpacity(0.35)
        : (danger ? cs.error : cs.onSurface.withOpacity(0.8));
    return Semantics(
      button: true,
      label: label,
      child: IosCardPress(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(BuildContext context, String text, {IconData? icon}) {
    final cs = Theme.of(context).colorScheme;
    final isDark = _isDark(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withOpacity(0.06)
            : Colors.black.withOpacity(0.04),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: cs.onSurface.withOpacity(0.65)),
            const SizedBox(width: 3),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: cs.onSurface.withOpacity(0.75),
            ),
          ),
        ],
      ),
    );
  }

  Widget _poster(BuildContext context, AppLocalizations l10n) {
    final cs = Theme.of(context).colorScheme;
    final isDark = _isDark(context);
    final posterPath =
        part.posterPath ??
        (part.resultPath != null && part.resultPath!.isNotEmpty
            ? GeneratedVideoStore.posterPathFor(part.resultPath!)
            : null);
    final placeholder = Container(
      height: 220,
      width: double.infinity,
      color: isDark
          ? Colors.black.withOpacity(0.45)
          : Colors.black.withOpacity(0.08),
      alignment: Alignment.center,
      child: Icon(Lucide.Video, size: 40, color: cs.onSurface.withOpacity(0.4)),
    );
    Widget image = placeholder;
    if (posterPath != null && posterPath.isNotEmpty) {
      image = Image.file(
        File(posterPath),
        height: 260,
        width: double.infinity,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => placeholder,
      );
    }
    return Semantics(
      image: true,
      label: l10n.videoJobPlay,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 300),
              child: image,
            ),
          ),
          Material(
            color: Colors.black.withOpacity(0.45),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _play,
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: Icon(Lucide.Play, size: 24, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final isDark = _isDark(context);
    final caps = _capabilities(context);
    final status = _statusLabel(l10n);
    final errorText = _errorLabel(l10n);
    final succeeded =
        part.jobState == VideoJobState.succeeded &&
        (part.resultPath ?? '').isNotEmpty;
    final missing = succeeded && _fileExists == false;
    final showRetryDownload =
        part.taskId != null &&
        part.taskId!.isNotEmpty &&
        (part.jobState == VideoJobState.failed ||
            part.jobState == VideoJobState.interrupted) &&
        (part.resultPath ?? '').isEmpty;
    final elapsed = () {
      final created = part.createdAtMs;
      if (part.isTerminal || created == null) return null;
      final diff = _now.millisecondsSinceEpoch - created;
      final secs = (diff / 1000).floor();
      return secs < 0 ? 0 : secs;
    }();
    final progress = part.progress;
    final validProgress = progress != null && progress >= 0 && progress <= 100;

    final budgetBytes = part.inputRoles.fold<int>(
      0,
      (sum, input) => sum + (input.sizeBytes ?? 0),
    );
    final showBudget = part.inputRoles.isNotEmpty && budgetBytes > 0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Semantics(
            container: true,
            label: '${l10n.videoModelBadge}: ${_modelLabel()} — $status',
            child: Container(
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withOpacity(0.04) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withOpacity(0.08)
                      : Colors.black.withOpacity(0.08),
                ),
              ),
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Lucide.Video, size: 16, color: cs.primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _modelLabel(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: cs.onSurface,
                          ),
                        ),
                      ),
                      if (!part.isTerminal)
                        Semantics(
                          button: true,
                          label: l10n.videoJobCancel,
                          child: TextButton(
                            onPressed: widget.onCancel,
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              l10n.videoJobCancel,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Semantics(
                    liveRegion: true,
                    child: Row(
                      children: [
                        if (!part.isTerminal)
                          SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        if (!part.isTerminal) const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            status,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: part.jobState == VideoJobState.failed
                                  ? cs.error
                                  : cs.onSurface,
                            ),
                          ),
                        ),
                        if (elapsed != null)
                          Text(
                            '${elapsed}s',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: cs.onSurface.withOpacity(0.55),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (!part.isTerminal && validProgress) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progress / 100.0,
                        minHeight: 5,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _chip(context, _ratioLabel(l10n), icon: Lucide.Crop),
                      if (part.options.durationSec != null)
                        _chip(
                          context,
                          l10n.videoDurationSeconds(part.options.durationSec!),
                          icon: Lucide.Timer,
                        ),
                      if (part.options.resolution != null &&
                          part.options.resolution!.isNotEmpty)
                        _chip(
                          context,
                          part.options.resolution!,
                          icon: Lucide.Monitor,
                        ),
                      _chip(
                        context,
                        _modeLabel(l10n, caps),
                        icon: Lucide.Layers,
                      ),
                      if (showBudget)
                        _chip(
                          context,
                          l10n.videoBudgetUsage(
                            _formatBudget(budgetBytes),
                            _formatBudget(kVideoSourceMaxTotalBytes),
                          ),
                          icon: Lucide.HardDrive,
                        ),
                    ],
                  ),
                  if (succeeded) ...[
                    const SizedBox(height: 10),
                    if (missing)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withOpacity(0.04)
                              : Colors.black.withOpacity(0.03),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Lucide.Video,
                              size: 30,
                              color: cs.onSurface.withOpacity(0.35),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              l10n.videoJobFileMissing,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: cs.onSurface.withOpacity(0.7),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      _poster(context, l10n),
                    const SizedBox(height: 8),
                    if (!missing)
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          _actionButton(
                            icon: Lucide.Play,
                            label: l10n.videoJobPlay,
                            onTap: _play,
                          ),
                          if (_isDesktop)
                            _actionButton(
                              icon: Lucide.Download,
                              label: l10n.videoSaveAs,
                              onTap: _saveAs,
                            )
                          else
                            _actionButton(
                              icon: Lucide.Share,
                              label: l10n.videoJobShare,
                              onTap: _share,
                            ),
                          if (_isDesktop)
                            _actionButton(
                              icon: Lucide.FolderOpen,
                              label: l10n.videoShowInFolder,
                              onTap: _showInFolder,
                            ),
                          _actionButton(
                            icon: Lucide.Ellipsis,
                            label: l10n.videoJobMore,
                            onTap: _showMoreActions,
                          ),
                        ],
                      ),
                  ] else ...[
                    if (errorText != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        errorText,
                        style: TextStyle(fontSize: 12.5, color: cs.error),
                      ),
                    ],
                    if (part.isTerminal) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          if (showRetryDownload)
                            _actionButton(
                              icon: Lucide.RefreshCw,
                              label: l10n.videoJobRetryDownload,
                              onTap: widget.onRetryDownload,
                            ),
                          if (widget.onRegenerate != null)
                            _actionButton(
                              icon: Lucide.RotateCcw,
                              label: l10n.videoJobRegenerate,
                              onTap: _confirmRegenerate,
                            ),
                          _actionButton(
                            icon: Lucide.Ellipsis,
                            label: l10n.videoJobMore,
                            onTap: _showMoreActions,
                          ),
                        ],
                      ),
                    ],
                  ],
                  const SizedBox(height: 8),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => setState(() => _expanded = !_expanded),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Icon(
                            Lucide.MessageSquare,
                            size: 13,
                            color: cs.onSurface.withOpacity(0.55),
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              l10n.videoJobPrompt,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: cs.onSurface.withOpacity(0.65),
                              ),
                            ),
                          ),
                          Icon(
                            _expanded ? Lucide.ChevronUp : Lucide.ChevronDown,
                            size: 14,
                            color: cs.onSurface.withOpacity(0.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    part.prompt,
                    maxLines: _expanded ? 20 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.35,
                      color: cs.onSurface.withOpacity(0.78),
                    ),
                  ),
                  if (_expanded && part.inputRoles.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final input in part.inputRoles)
                          _chip(
                            context,
                            '${switch (input.role) {
                              VideoSourceRole.firstFrame => l10n.videoFirstFrame,
                              VideoSourceRole.lastFrame => l10n.videoLastFrame,
                              VideoSourceRole.referenceImage => l10n.videoInputModeReferences,
                            }} · ${p.basename(input.path)}',
                            icon: Lucide.Image,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
