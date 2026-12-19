import 'dart:async';
import 'dart:io' show Directory, File;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_animate/flutter_animate.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:provider/provider.dart';

import '../../../l10n/app_localizations.dart';
import '../../../main.dart';
import '../../../shared/widgets/interactive_drawer.dart';
import '../../../shared/responsive/breakpoints.dart';
import '../../../theme/design_tokens.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/providers/assistant_provider.dart';
import '../../../core/utils/reasoning_capabilities.dart';
import '../../../core/providers/quick_phrase_provider.dart';
import '../../../core/providers/instruction_injection_provider.dart';
import '../../../core/providers/skills_provider.dart';
import '../../../core/models/skill.dart';
import '../../../core/services/android_background.dart';
import '../../../core/services/background/background_run_monitor.dart';
import '../../../core/services/chat/chat_service.dart';
import '../../../core/services/video/video_model_capabilities.dart';
import '../../../core/services/video/video_model_registry.dart';
import '../models/video_composer_draft.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/chat/storage/chat_storage_gate.dart';
import '../../../core/services/workspace/workspace_resolver.dart';
import '../../../core/models/chat_message.dart';
import '../../../core/models/chat_input_data.dart';
import '../../../core/models/context_checkpoint.dart';
import '../../../core/services/agent/subagent_mention.dart';
import '../../../core/services/chat/tool_replay.dart';
import '../../../core/services/android_process_text.dart';
import '../../../utils/sandbox_path_resolver.dart';
import '../../../utils/platform_utils.dart';
import '../../../desktop/search_provider_popover.dart';
import '../../../desktop/reasoning_budget_popover.dart';
import '../../../desktop/addons_popover.dart';
import '../../../desktop/workspace_popover.dart';
import '../../../desktop/quick_phrase_popover.dart';
import '../../../desktop/instruction_injection_popover.dart';
import '../../../desktop/skills_popover.dart';
import '../services/android_incoming_share.dart';
import '../widgets/skills_sheet.dart';
import '../../../desktop/desktop_context_menu.dart';
import '../../../desktop/context_checkpoints_dialog.dart';
import '../../chat/widgets/bottom_tools_sheet.dart';
import '../../chat/widgets/reasoning_budget_sheet.dart';
import '../../chat/widgets/compress_context_dialog.dart';
import '../../chat/widgets/context_management_sheet.dart';
import '../../chat/widgets/todo_plan_sheet.dart';
import '../../../shared/widgets/loading_dialog_card.dart';
import '../../../shared/widgets/ios_form_text_field.dart';
import '../../../shared/widgets/ios_tactile.dart';
import '../../../theme/app_font_weights.dart';
import '../controllers/home_view_model.dart';
import '../controllers/scroll_controller.dart';
import '../services/compression_service.dart';
import '../services/context_usage_service.dart';
import '../../../shared/widgets/snackbar.dart';
import '../../../icons/lucide_adapter.dart';
import '../../search/widgets/search_settings_sheet.dart';
import '../../model/widgets/model_select_sheet.dart';
import '../../mcp/pages/mcp_page.dart';
import '../../provider/pages/providers_page.dart';
import '../widgets/addons_menu.dart';
import '../widgets/message_queue_dock.dart';
import '../../quick_phrase/pages/quick_phrases_page.dart';
import '../../quick_phrase/widgets/quick_phrase_menu.dart';
import '../widgets/chat_input_bar.dart';
import '../widgets/mini_map_popover.dart';
import '../widgets/instruction_injection_sheet.dart';
import '../../ai_team/pages/ai_team_page.dart';
import '../../chat/widgets/workspace_sheet.dart';
import '../widgets/instruction_prompt_sheet.dart';
import '../widgets/scroll_nav_buttons.dart';
import '../widgets/selection_toolbar.dart';
import '../widgets/message_list_view.dart';
import '../widgets/home_back_scope.dart';

import '../widgets/chat_input_section.dart';
import '../widgets/chat_storage_recovery_overlay.dart';
import '../widgets/chat_storage_startup_overlay.dart';
import '../utils/chat_layout_constants.dart';
import '../controllers/home_page_controller.dart';
import 'home_mobile_layout.dart';
import 'home_desktop_layout.dart';

import '../../../features/voice_chat/pages/voice_chat_screen.dart';
import '../../../features/voice_chat/pages/live_call_screen.dart';

enum _MigrationBackupChoice { backup, skip, cancel }

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin, RouteAware, WidgetsBindingObserver {
  // ============================================================================
  // UI Controllers (owned by State for lifecycle management)
  // ============================================================================

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final InteractiveDrawerController _drawerController =
      InteractiveDrawerController();
  final ValueNotifier<int> _assistantPickerCloseTick = ValueNotifier<int>(0);
  final FocusNode _inputFocus = FocusNode();
  final TextEditingController _inputController = TextEditingController();
  final ChatInputBarController _mediaController = ChatInputBarController();
  final ScrollController _scrollController = ChatAutoFollowScrollController();
  final GlobalKey _inputBarKey = GlobalKey();
  final GlobalKey _scrollMiniMapKey = GlobalKey();
  final GlobalKey _topWorkspaceKey = GlobalKey();
  StreamSubscription<String>? _processTextSub;
  StreamSubscription<void>? _incomingShareSub;
  StreamSubscription<String>? _backgroundOpenSub;
  String? _pendingBackgroundOpenId;
  Future<void> _incomingShareQueue = Future<void>.value();
  bool _chatInitialized = false;
  Future<void> _migrationKeepAliveQueue = Future<void>.value();
  bool _migrationKeepAliveEnabledByUs = false;
  bool _migrationKeepAliveShouldRestore = false;
  final Set<String> _processedIncomingShareIds = <String>{};
  final Set<String> _notifiedIncomingShareFailures = <String>{};

  /// Set by a delegated-result card's Continue action; consumed by the next
  /// composer send and carried on [ChatInputData].
  String? _pendingSubagentSessionId;
  String? _pendingSubagentProfileId;
  String? _lastAutocompleteConversationId;
  int _autocompleteSkillsRefreshSeq = 0;

  /// Serializes Android back-to-new-chat requests so a double back press
  /// cannot create two drafts.
  bool _backToNewChatInFlight = false;

  // ============================================================================
  // Page Controller (manages all business logic and state)
  // ============================================================================

  late HomePageController _controller;

  // ============================================================================
  // Lifecycle
  // ============================================================================

  @override
  void initState() {
    super.initState();
    try {
      WidgetsBinding.instance.addObserver(this);
    } catch (_) {}

    _controller = HomePageController(
      context: context,
      vsync: this,
      scaffoldKey: _scaffoldKey,
      inputBarKey: _inputBarKey,
      inputFocus: _inputFocus,
      inputController: _inputController,
      mediaController: _mediaController,
      scrollController: _scrollController,
    );

    _controller.addListener(_onControllerChanged);
    _drawerController.addListener(_onDrawerValueChanged);

    // P2-2: tray status rows / notification taps ask for a conversation id;
    // the chat page is the only place that can actually open it.
    _backgroundOpenSub = BackgroundRunMonitor.instance.openRequests.listen(
      _openConversationFromBackground,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final pending = await NotificationService.consumeLaunchConversationId();
        if (pending != null) {
          BackgroundRunMonitor.instance.requestOpen(pending);
        }
      } catch (_) {}
    });

    unawaited(_initializeChat());
    _initProcessText();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _controller.measureInputBar();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null) {
      routeObserver.subscribe(this, route);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _controller.onAppLifecycleStateChanged(state);
    if (state == AppLifecycleState.resumed) {
      _drainIncomingShares();
    }
  }

  @override
  void didPushNext() {
    _controller.onDidPushNext();
  }

  @override
  void didPopNext() {
    _controller.onDidPopNext();
  }

  @override
  void dispose() {
    try {
      WidgetsBinding.instance.removeObserver(this);
    } catch (_) {}
    _processTextSub?.cancel();
    _incomingShareSub?.cancel();
    _backgroundOpenSub?.cancel();
    _controller.removeListener(_onControllerChanged);
    _drawerController.removeListener(_onDrawerValueChanged);
    _inputFocus.dispose();
    _inputController.dispose();
    _scrollController.dispose();
    _controller.dispose();
    routeObserver.unsubscribe(this);
    super.dispose();
  }

  void _onControllerChanged() {
    if (_chatInitialized) {
      final currentConvId = _controller.currentConversation?.id;
      if (currentConvId != _lastAutocompleteConversationId) {
        _lastAutocompleteConversationId = currentConvId;
        unawaited(_refreshAutocompleteSkills());
      }
    }
    if (mounted) setState(() {});
  }

  void _onDrawerValueChanged() {
    _controller.onDrawerValueChanged(_drawerController.value);
    // Close assistant picker when drawer closes
    if (_drawerController.value < 0.95) {
      final sp = context.read<SettingsProvider>();
      if (!sp.keepAssistantListExpandedOnSidebarClose) {
        _assistantPickerCloseTick.value++;
      }
    }
  }

  void _initProcessText() {
    if (!PlatformUtils.isAndroid) return;
    AndroidProcessText.ensureInitialized();
    _processTextSub = AndroidProcessText.stream.listen(_handleProcessText);
    AndroidProcessText.getInitialText().then((text) {
      if (text != null) {
        _handleProcessText(text);
      }
    });
    AndroidIncomingShare.ensureInitialized();
    _incomingShareSub = AndroidIncomingShare.changes.listen((_) {
      _drainIncomingShares();
    });
    _drainIncomingShares();
  }

  /// Runs (or retries) chat initialization and resumes the startup work that
  /// must happen after storage is ready. The overlay owns the visible error;
  /// this method keeps the pending-share path parked until a retry succeeds.
  Future<void> _initializeChat() async {
    try {
      await _controller.initChat(
        backupPrompt: _promptMigrationBackup,
        onMigrationStarted: _startMigrationKeepAlive,
        onMigrationFinished: _stopMigrationKeepAlive,
      );
      if (!mounted) return;
      _chatInitialized = true;
      _lastAutocompleteConversationId = _controller.currentConversation?.id;
      _drainIncomingShares();
      _drainPendingBackgroundOpen();
      unawaited(_refreshAutocompleteSkills());
    } catch (_) {
      // Chat storage status/overlay is the source of truth and offers Retry.
    }
  }

  // A one-time migration can outlive the foreground activity. Keep Android's
  // data-sync foreground service alive while it runs, then restore the user's
  // background setting. The queue serializes start/stop so a fast migration
  // cannot leave the service enabled after the import finishes.
  Future<void> _startMigrationKeepAlive() {
    return _queueMigrationKeepAlive(_enableMigrationKeepAlive);
  }

  Future<void> _stopMigrationKeepAlive() {
    return _queueMigrationKeepAlive(_disableMigrationKeepAlive);
  }

  Future<void> _queueMigrationKeepAlive(Future<void> Function() action) {
    _migrationKeepAliveQueue = _migrationKeepAliveQueue
        .then((_) => action())
        .catchError((Object _) {});
    return _migrationKeepAliveQueue;
  }

  Future<void> _enableMigrationKeepAlive() async {
    if (!mounted || !PlatformUtils.isAndroid) return;
    if (_migrationKeepAliveEnabledByUs) return;

    final l10n = AppLocalizations.of(context)!;
    final mode = context.read<SettingsProvider>().androidBackgroundChatMode;

    // The normal startup path may already have enabled background execution
    // from the user's setting. Never turn that off when migration ends.
    if (await AndroidBackgroundManager.isEnabled()) {
      _migrationKeepAliveShouldRestore = false;
      return;
    }

    final initialized = await AndroidBackgroundManager.ensureInitialized(
      notificationTitle: l10n.chatStorageMigrationNotificationTitle,
      notificationText: l10n.chatStorageMigrationNotificationText,
    );
    if (!initialized) return;

    await AndroidBackgroundManager.setEnabled(true);
    _migrationKeepAliveEnabledByUs = true;
    _migrationKeepAliveShouldRestore = mode == AndroidBackgroundChatMode.off;
  }

  Future<void> _disableMigrationKeepAlive() async {
    if (!_migrationKeepAliveEnabledByUs) return;
    final shouldRestore = _migrationKeepAliveShouldRestore;
    _migrationKeepAliveEnabledByUs = false;
    _migrationKeepAliveShouldRestore = false;
    if (shouldRestore) {
      await AndroidBackgroundManager.setEnabled(false);
    }
  }

  Future<bool> _restoreStorageBackup() async {
    final l10n = AppLocalizations.of(context)!;
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const <String>['zip'],
    );
    final path = picked?.files.single.path;
    if (path == null || !mounted) return false;

    final chatService = context.read<ChatService>();
    final backup = File(path);
    // Chats-only transactional restore: the archive is validated and imported
    // into a staging database, which is published before any live row is
    // touched. A failure leaves the existing chat data in place. Settings are
    // not applied here, so ChatBackupRestorer does not read or decrypt them.
    final result = await chatService.restoreChatBackup(backup);
    if (!mounted) return false;
    await _initializeChat();
    if (!mounted) return false;
    showAppSnackBar(
      context,
      message: result.settingsApplied
          ? l10n.chatStorageRecoveryRestoreDone
          : (result.settingsError ?? l10n.chatStorageRecoveryRestoreDone),
      type: result.settingsApplied
          ? NotificationType.success
          : NotificationType.warning,
    );
    return true;
  }

  Future<void> _rebuildStorageFromHive() async {
    final l10n = AppLocalizations.of(context)!;
    final chatService = context.read<ChatService>();
    await chatService.rebuildFromLegacyHive();
    if (!mounted) return;
    await _initializeChat();
    if (!mounted) return;
    showAppSnackBar(
      context,
      message: l10n.chatStorageRecoveryRebuildDone,
      type: NotificationType.success,
    );
  }

  Future<void> _resetChatStorage() async {
    final l10n = AppLocalizations.of(context)!;
    final chatService = context.read<ChatService>();
    await _controller.videoJobManager.cancelAll();
    await chatService.resetChatStorage();
    if (!mounted) return;
    await _initializeChat();
    if (!mounted) return;
    showAppSnackBar(
      context,
      message: l10n.chatStorageRecoveryResetDone,
      type: NotificationType.success,
    );
  }

  /// §8.2.2: ask before the one-time Hive import. A backup failure or a
  /// cancelled folder picker aborts before the temp database is created; Hive
  /// remains untouched for an explicit retry or rebuild.
  Future<ChatMigrationBackupDecision> _promptMigrationBackup() async {
    if (!mounted) return const ChatMigrationBackupDecision.skip();
    final l10n = AppLocalizations.of(context)!;
    final choice = await showDialog<_MigrationBackupChoice>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return AlertDialog(
          title: Text(l10n.chatMigrationBackupTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.chatMigrationBackupBody,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(
                  color: cs.primaryContainer.withValues(alpha: 0.32),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Lucide.Database, size: 17, color: cs.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.chatMigrationBackupRecommended,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: cs.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.of(ctx).pop(_MigrationBackupChoice.cancel),
              child: Text(l10n.homePageCancel),
            ),
            TextButton(
              onPressed: () =>
                  Navigator.of(ctx).pop(_MigrationBackupChoice.skip),
              child: Text(l10n.chatMigrationBackupSkip),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(ctx).pop(_MigrationBackupChoice.backup),
              child: Text(l10n.chatMigrationBackupNow),
            ),
          ],
        );
      },
    );
    if (!mounted) return const ChatMigrationBackupDecision.cancel();

    switch (choice) {
      case _MigrationBackupChoice.backup:
        String? folder;
        try {
          folder = await FilePicker.platform.getDirectoryPath(
            dialogTitle: l10n.chatMigrationBackupFolderTitle,
          );
        } catch (e) {
          if (mounted) {
            showAppSnackBar(
              context,
              message: e.toString(),
              type: NotificationType.error,
            );
          }
          return const ChatMigrationBackupDecision.cancel();
        }
        if (folder == null || folder.trim().isEmpty) {
          return const ChatMigrationBackupDecision.cancel();
        }
        return ChatMigrationBackupDecision.backup(Directory(folder));
      case _MigrationBackupChoice.skip:
        return const ChatMigrationBackupDecision.skip();
      case _MigrationBackupChoice.cancel:
      case null:
        return const ChatMigrationBackupDecision.cancel();
    }
  }

  /// P2-2: open a conversation requested by a tray status click or an Android
  /// notification tap. Requests that arrive before `initChat()` finished (a
  /// cold-start notification tap) are parked and drained afterwards so the
  /// switch never runs against an uninitialized chat service.
  Future<void> _openConversationFromBackground(String conversationId) async {
    final id = conversationId.trim();
    if (id.isEmpty) return;
    if (!mounted || !_chatInitialized) {
      _pendingBackgroundOpenId = id;
      return;
    }
    _pendingBackgroundOpenId = null;
    try {
      await _controller.switchConversationAnimated(id);
    } catch (_) {}
  }

  void _drainPendingBackgroundOpen() {
    final id = _pendingBackgroundOpenId;
    if (id == null) return;
    _pendingBackgroundOpenId = null;
    unawaited(_openConversationFromBackground(id));
  }

  /// Android back from a conversation: open a fresh new chat in the project the
  /// user was just viewing, so the next system back leaves the app instead of
  /// dropping the user out of a conversation unexpectedly.
  ///
  /// The sidebar already syncs the active project when a conversation is
  /// tapped; a notification/deep-link switch may not, so mirror it here before
  /// the draft is created (new chats inherit the active project). Conversations
  /// without a project id keep the currently active one.
  ///
  /// An in-flight generation is deliberately not stopped: it keeps streaming in
  /// the background, exactly like switching conversations.
  Future<void> _openNewChatFromBack() async {
    if (_backToNewChatInFlight) return;
    _backToNewChatInFlight = true;
    try {
      final assistantId = _controller.currentConversation?.assistantId;
      if (assistantId != null && assistantId.isNotEmpty) {
        final assistants = context.read<AssistantProvider>();
        if (assistants.currentAssistantId != assistantId &&
            assistants.getById(assistantId) != null) {
          await assistants.setCurrentAssistant(assistantId);
        }
      }
      if (!mounted) return;
      await _controller.createNewConversationAnimated();
    } finally {
      _backToNewChatInFlight = false;
    }
  }

  /// Applies pending Android shares to the composer draft. Runs only after
  /// `initChat()` finished (so attachments land in a live input bar) and is
  /// serialized so overlapping shares cannot interleave.
  void _drainIncomingShares() {
    if (!PlatformUtils.isAndroid || !_chatInitialized || !mounted) return;
    _incomingShareQueue = _incomingShareQueue
        .then((_) async {
          final shares = await AndroidIncomingShare.getPendingShares();
          for (final share in shares) {
            if (!mounted) return;
            final id = share['id']?.toString() ?? '';
            if (id.isEmpty) continue;
            if (_processedIncomingShareIds.contains(id)) {
              await AndroidIncomingShare.acknowledge(id);
              continue;
            }
            var fileCount = 0;
            try {
              final rawFiles = share['files'];
              final files = rawFiles is List
                  ? rawFiles.cast<Object?>()
                  : const <Object?>[];
              fileCount = files.length;
              final failedFiles =
                  await _controller.importSharedFiles(files) +
                  ((share['failedFiles'] as num?)?.toInt() ?? 0);
              if (!mounted) return;

              final text = share['text']?.toString() ?? '';
              if (text.isNotEmpty) _appendIncomingShareText(text);
              if (failedFiles > 0) {
                _notifyIncomingShareFailure(id, failedFiles);
              }
              // Draft first, then acknowledge: a crash in between imports the share
              // again on the next launch (recoverable), whereas acknowledging first
              // would silently drop the shared text.
              _processedIncomingShareIds.add(id);
              await AndroidIncomingShare.acknowledge(id);
            } catch (_) {
              // Keep the share pending so it can be retried after foreground/startup,
              // but never let it fail silently.
              if (mounted && fileCount > 0) {
                _notifyIncomingShareFailure(id, fileCount);
              }
            }
          }
        })
        .catchError((_) {});
  }

  /// Shows the share-import warning at most once per share id: a share that
  /// stays pending is retried on every resume, and repeating the toast would
  /// turn one bad file into a stream of notifications.
  void _notifyIncomingShareFailure(String id, int count) {
    if (!_notifiedIncomingShareFailures.add(id)) return;
    showAppSnackBar(
      context,
      message: AppLocalizations.of(context)!.incomingShareFilesFailed(count),
      type: NotificationType.warning,
      duration: const Duration(seconds: 5),
    );
  }

  void _appendIncomingShareText(String text) {
    final value = _inputController.value;
    final next = AndroidIncomingShare.mergeShareText(value.text, text);
    if (next == value.text) return;
    _inputController.value = value.copyWith(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
      composing: TextRange.empty,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _controller.forceScrollToBottomSoon(animate: false);
      _inputFocus.requestFocus();
    });
  }

  void _handleProcessText(String text) {
    if (!mounted) return;
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    final current = _inputController.text;
    final selection = _inputController.selection;
    final start = (selection.start >= 0 && selection.start <= current.length)
        ? selection.start
        : current.length;
    final end =
        (selection.end >= 0 &&
            selection.end <= current.length &&
            selection.end >= start)
        ? selection.end
        : start;
    final next = current.replaceRange(start, end, trimmed);
    _inputController.value = _inputController.value.copyWith(
      text: next,
      selection: TextSelection.collapsed(offset: start + trimmed.length),
      composing: TextRange.empty,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _controller.forceScrollToBottomSoon(animate: false);
      _inputFocus.requestFocus();
    });
  }

  // Voice Chat Logic
  void _startVoiceChat() async {
    final settings = context.read<SettingsProvider>();
    if (settings.usingLiveApi) {
      if (!settings.liveApiConfigured) {
        showAppSnackBar(
          context,
          message: AppLocalizations.of(context)!.liveApiCallNotConfiguredHint,
          type: NotificationType.warning,
          duration: const Duration(seconds: 5),
        );
        return;
      }
      if (_controller.currentConversation == null) {
        await _controller.createNewConversationAnimated();
      }
      if (!mounted) return;
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (context) => LiveCallScreen()));
      return;
    }
    if (_controller.currentConversation == null) {
      await _controller.createNewConversationAnimated();
    }
    if (!mounted) return;
    // Navigate to the voice chat screen
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => VoiceChatScreen(
          onTurnFinished: (conversationId) {
            unawaited(_controller.generateTitleFor(conversationId));
          },
        ),
      ),
    );
  }

  Future<void> _openWorkspace() async {
    if (_controller.currentConversation == null) {
      await _controller.createNewConversationAnimated();
    }
    final conversationId = _controller.currentConversation?.id;
    if (conversationId == null || !mounted) return;
    if (PlatformUtils.isDesktop) {
      await showDesktopWorkspacePopover(
        context,
        anchorKey: _topWorkspaceKey,
        conversationId: conversationId,
      );
    } else {
      await showWorkspaceSheet(context, conversationId: conversationId);
    }
  }

  // ============================================================================
  // Build Methods
  // ============================================================================

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final cs = Theme.of(context).colorScheme;

    final title =
        ((_controller.currentConversation?.title ?? '').trim().isNotEmpty)
        ? _controller.currentConversation!.title
        : _controller.titleForLocale();

    final content = width >= AppBreakpoints.tablet
        ? _buildTabletLayout(context, title: title, cs: cs)
        : _buildMobileLayout(context, title: title, cs: cs);

    // The overlay is the only widget allowed to observe startup progress;
    // `ChatService` also notifies on every message, so watching it at the
    // page root would rebuild the whole chat surface.
    Widget home = Stack(
      fit: StackFit.expand,
      children: [
        content,
        ChatStorageStartupOverlay(onRetry: _initializeChat),
        ChatStorageRecoveryHost(
          onRestoreBackup: _restoreStorageBackup,
          onRebuildFromHive: _rebuildStorageFromHive,
          onReset: _resetChatStorage,
          onRetry: _initializeChat,
        ),
      ],
    );

    // Android: two-level back. A conversation returns to a fresh new chat in
    // the same project; only the new-chat page lets the system back leave the
    // app. Other platforms keep their existing route behavior.
    if (PlatformUtils.isAndroid) {
      home = HomeBackScope(
        drawerController: _drawerController,
        isSelecting: () => _controller.selecting,
        isNewChatSurface: () => _controller.isNewChatSurface,
        onCancelSelection: _controller.cancelSelection,
        onOpenNewChat: () => unawaited(_openNewChatFromBack()),
        child: home,
      );
    }
    return home;
  }

  Widget _buildMobileLayout(
    BuildContext context, {
    required String title,
    required ColorScheme cs,
  }) {
    return HomeMobileScaffold(
      scaffoldKey: _scaffoldKey,
      drawerController: _drawerController,
      assistantPickerCloseTick: _assistantPickerCloseTick,
      loadingConversationIds: _controller.loadingConversationIds,
      title: title,
      onToggleDrawer: () => _drawerController.toggle(),
      onDismissKeyboard: _controller.dismissKeyboard,
      onSelectConversation: (id) {
        _controller.switchConversationAnimated(id);
      },
      onNewConversation: () async {
        await _controller.createNewConversationAnimated();
      },
      onExportConversations: _controller.exportConversations,
      onCreateNewConversation: () async {
        await _controller.createNewConversationAnimated();
        if (mounted) {
          _controller.forceScrollToBottomSoon(animate: false);
        }
      },
      onOpenWorkspace: _openWorkspace,
      body: _wrapWithDropTarget(_buildMobileBody(context, cs)),
    );
  }

  Widget _buildMobileBody(BuildContext context, ColorScheme cs) {
    return Stack(
      children: [
        // Background
        _buildChatBackground(context, cs),
        // Main content
        Padding(
          padding: EdgeInsets.only(
            top: kToolbarHeight + MediaQuery.paddingOf(context).top,
          ),
          child: Column(
            children: [
              Expanded(
                child: Builder(
                  builder: (context) {
                    final content = KeyedSubtree(
                      key: ValueKey<String>(
                        _controller.currentConversation?.id ?? 'none',
                      ),
                      child: _buildMessageListView(
                        context,
                        dividerPadding: const EdgeInsets.symmetric(
                          vertical: 10,
                          horizontal: AppSpacing.md,
                        ),
                      ),
                    );
                    final isAndroid =
                        Theme.of(context).platform == TargetPlatform.android;
                    Widget w = content;
                    if (!isAndroid) {
                      w = w
                          .animate(
                            key: ValueKey(
                              'mob_body_' +
                                  (_controller.currentConversation?.id ??
                                      'none'),
                            ),
                          )
                          .fadeIn(duration: 200.ms, curve: Curves.easeOutCubic);
                      w = FadeTransition(
                        opacity: _controller.convoFade,
                        child: w,
                      );
                    }
                    return w;
                  },
                ),
              ),
              // Manual compression runs as a non-blocking banner so the user
              // can switch conversations or cancel by request id.
              _buildCompressionBanner(),
              // Live plan dock: conversation-backed, stays while the latest
              // plan has an incomplete item (running or idle), expands
              // in-place above the composer.
              _buildTodoPlanLiveDock(),
              // Turn queue dock (plan §4.2): only for the current conversation
              // with queued items; the pause banner exposes Resume.
              _buildMessageQueueDock(),
              // Input bar
              NotificationListener<SizeChangedLayoutNotification>(
                onNotification: (n) {
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => _controller.measureInputBar(),
                  );
                  return false;
                },
                child: SizeChangedLayoutNotifier(
                  child: Builder(
                    builder: (context) =>
                        _buildChatInputBar(context, isTablet: false),
                  ),
                ),
              ),
            ],
          ),
        ),
        // Selection toolbar overlay
        _buildSelectionToolbarOverlay(),
        // Scroll navigation buttons
        _buildScrollButtons(),
      ],
    );
  }

  Widget _buildTabletLayout(
    BuildContext context, {
    required String title,
    required ColorScheme cs,
  }) {
    _controller.initDesktopUi();

    return HomeDesktopScaffold(
      scaffoldKey: _scaffoldKey,
      workspaceKey: _topWorkspaceKey,
      assistantPickerCloseTick: _assistantPickerCloseTick,
      loadingConversationIds: _controller.loadingConversationIds,
      title: title,
      tabletSidebarOpen: _controller.tabletSidebarOpen,
      rightSidebarOpen: _controller.rightSidebarOpen,
      embeddedSidebarWidth: _controller.embeddedSidebarWidth,
      rightSidebarWidth: _controller.rightSidebarWidth,
      sidebarMinWidth: HomePageController.sidebarMinWidth,
      sidebarMaxWidth: HomePageController.sidebarMaxWidth,
      onToggleSidebar: _controller.toggleTabletSidebar,
      onToggleRightSidebar: _controller.toggleRightSidebar,
      onSelectConversation: (id) {
        _controller.switchConversationAnimated(id);
      },
      onNewConversation: () async {
        await _controller.createNewConversationAnimated();
      },
      onExportConversations: _controller.exportConversations,
      onCreateNewConversation: () async {
        await _controller.createNewConversationAnimated();
        if (mounted) _controller.forceScrollToBottomSoon(animate: false);
      },
      onSidebarWidthChanged: _controller.updateSidebarWidth,
      onSidebarWidthChangeEnd: _controller.saveSidebarWidth,
      onRightSidebarWidthChanged: _controller.updateRightSidebarWidth,
      onRightSidebarWidthChangeEnd: _controller.saveRightSidebarWidth,
      buildAssistantBackground: _buildAssistantBackground,
      onOpenWorkspace: _openWorkspace,
      body: _wrapWithDropTarget(_buildTabletBody(context, cs)),
    );
  }

  Widget _buildTabletBody(BuildContext context, ColorScheme cs) {
    return Stack(
      children: [
        Padding(
          padding: EdgeInsets.only(
            top: kToolbarHeight + MediaQuery.paddingOf(context).top,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: FadeTransition(
                  opacity: _controller.convoFade,
                  child:
                      KeyedSubtree(
                            key: ValueKey<String>(
                              _controller.currentConversation?.id ?? 'none',
                            ),
                            child: _buildMessageListView(
                              context,
                              dividerPadding: const EdgeInsets.symmetric(
                                vertical: 8,
                                horizontal: 12,
                              ),
                            ),
                          )
                          .animate(
                            key: ValueKey(
                              'tab_body_' +
                                  (_controller.currentConversation?.id ??
                                      'none'),
                            ),
                          )
                          .fadeIn(duration: 200.ms, curve: Curves.easeOutCubic),
                ),
              ),
              _buildCompressionBanner(),
              // Live plan dock (Phase 3), same idle-persistent contract as
              // mobile: hide only when the plan is complete/cleared/absent.
              _buildTodoPlanLiveDock(),
              // Turn queue dock (plan §4.2), same contract as the mobile layout.
              _buildMessageQueueDock(),
              NotificationListener<SizeChangedLayoutNotification>(
                onNotification: (n) {
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => _controller.measureInputBar(),
                  );
                  return false;
                },
                child: SizeChangedLayoutNotifier(
                  child: Builder(
                    builder: (context) {
                      Widget input = _buildChatInputBar(
                        context,
                        isTablet: true,
                      );
                      input = Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: ChatLayoutConstants.maxInputWidth,
                          ),
                          child: input,
                        ),
                      );
                      return input;
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
        _buildSelectionToolbarOverlay(),
        _buildScrollButtons(),
      ],
    );
  }

  // ============================================================================
  // UI Component Builders
  // ============================================================================

  Widget _buildChatBackground(BuildContext context, ColorScheme cs) {
    return Builder(
      builder: (context) {
        final bg = context
            .watch<AssistantProvider>()
            .currentAssistant
            ?.background;
        final maskStrength = context
            .watch<SettingsProvider>()
            .chatBackgroundMaskStrength;
        if (bg == null || bg.trim().isEmpty) return const SizedBox.shrink();
        ImageProvider provider;
        if (bg.startsWith('http')) {
          provider = NetworkImage(bg);
        } else {
          final localPath = SandboxPathResolver.fix(bg);
          final file = File(localPath);
          if (!file.existsSync()) return const SizedBox.shrink();
          provider = FileImage(file);
        }
        return Positioned.fill(
          child: Stack(
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    image: DecorationImage(
                      image: provider,
                      fit: BoxFit.cover,
                      colorFilter: ColorFilter.mode(
                        Colors.black.withOpacity(0.04),
                        BlendMode.srcATop,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: () {
                          final top = (0.20 * maskStrength).clamp(0.0, 1.0);
                          final bottom = (0.50 * maskStrength).clamp(0.0, 1.0);
                          return [
                            cs.background.withOpacity(top),
                            cs.background.withOpacity(bottom),
                          ];
                        }(),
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

  Widget _buildAssistantBackground(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final assistant = context.watch<AssistantProvider>().currentAssistant;
    final bgRaw = (assistant?.background ?? '').trim();
    Widget? bg;
    if (bgRaw.isNotEmpty) {
      if (bgRaw.startsWith('http')) {
        bg = Image.network(
          bgRaw,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        );
      } else {
        try {
          final fixed = SandboxPathResolver.fix(bgRaw);
          final f = File(fixed);
          if (f.existsSync()) {
            bg = Image(image: FileImage(f), fit: BoxFit.cover);
          }
        } catch (_) {}
      }
    }
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: cs.background),
          if (bg != null) Opacity(opacity: 0.9, child: bg),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  cs.background.withOpacity(0.08),
                  cs.background.withOpacity(0.36),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageListView(
    BuildContext context, {
    required EdgeInsetsGeometry dividerPadding,
  }) {
    return MessageListView(
      scrollController: _scrollController,
      messages: _controller.messages,
      versionSelections: _controller.versionSelections,
      currentConversation: _controller.currentConversation,
      messageKeys: _controller.messageKeys,
      reasoning: _controller.reasoning,
      reasoningSegments: _controller.reasoningSegments,
      toolParts: _controller.toolParts,
      videoParts: _controller.videoParts,
      onVideoCancel: (part) =>
          unawaited(_controller.cancelVideoForMessage(part.messageId)),
      onVideoRetryDownload: (id) =>
          unawaited(_controller.retryVideoDownload(id)),
      onVideoRegenerate: (part) =>
          unawaited(_controller.regenerateVideoTurn(part)),
      onVideoDelete: (part) => unawaited(_controller.deleteVideoTurn(part)),
      onVideoLoadPrompt: (part) => unawaited(_loadVideoPrompt(part)),
      answerReviews: _controller.answerReviews,
      contextCheckpoints: _controller.currentConversation == null
          ? const <ContextCheckpoint>[]
          : _controller.getContextCheckpoints(
              _controller.currentConversation!.id,
            ),
      onEditCheckpoint: (checkpoint) =>
          unawaited(_editCheckpointSummary(checkpoint)),
      onRestoreOriginalCheckpoint: (checkpoint) => unawaited(
        _controller.editCheckpointSummary(
          checkpoint.id,
          checkpoint.originalSummary,
        ),
      ),
      onRecompressCheckpoint: (checkpoint) =>
          unawaited(_showCompressContextOptions(recompressTarget: checkpoint)),
      onRevokeCheckpoint: (checkpoint) =>
          unawaited(_controller.revokeCheckpoint(checkpoint.id)),
      onRestoreCheckpoint: (checkpoint) =>
          unawaited(_controller.restoreCheckpoint(checkpoint.id)),
      onDeleteCheckpoint: (checkpoint) =>
          unawaited(_confirmDeleteCheckpoint(checkpoint)),
      processGroupExplicitOpen: _controller.processGroupExplicitOpen,
      translations: _buildTranslationUiStates(),
      selecting: _controller.selecting,
      selectedItems: _controller.selectedItems,
      dividerPadding: dividerPadding,
      streamingContentNotifier: _controller.streamingContentNotifier,
      onVersionChange: (groupId, version) async {
        await _controller.setSelectedVersion(groupId, version);
      },
      onRegenerateMessage: (message) =>
          _controller.regenerateAtMessage(message),
      onResendMessage: (message) => _controller.regenerateAtMessage(message),
      onTranslateMessage: (message) => _controller.translateMessage(message),
      onEditMessage: (message) => _controller.editMessage(message),
      onDeleteMessage: (message, byGroup) =>
          _handleDeleteMessage(context, message, byGroup),
      onForkConversation: (message) => _controller.forkConversation(message),
      onShareMessage: (index, messages) =>
          _controller.shareMessage(index, messages),
      onSpeakMessage: (message) => _controller.speakMessage(message),

      onToggleSelection: (messageId, selected) {
        _controller.toggleSelection(messageId, selected);
      },
      onToggleReasoning: (messageId) {
        _controller.toggleReasoning(messageId);
      },
      onToggleTranslation: (messageId) {
        _controller.toggleTranslation(messageId);
      },
      onToggleReasoningSegment: (messageId, segmentIndex) {
        _controller.toggleReasoningSegment(messageId, segmentIndex);
      },
      onToggleProcessGroup: (messageId, open, forcedOpen) {
        // B1: the header is inert while a user-action card (approval /
        // ask_user) holds the group open.
        if (forcedOpen) return;
        // AnyBuff explicit-set semantics: pin the FLIPPED state of what the
        // widget is currently rendering — the widget is the single source of
        // truth for the open state the user actually saw.
        _controller.setProcessGroupOpen(messageId, !open);
      },
      onSubmitAskUserAnswer: (assistantMessageId, toolCallId, payload) {
        _controller.submitAskUserAnswer(
          assistantMessageId,
          toolCallId,
          payload,
        );
      },
      onResolveApproval:
          (assistantMessageId, toolCallId, {required approve}) async {
            await _controller.resolveApproval(
              assistantMessageId,
              toolCallId,
              approve: approve,
            );
          },
      onToolDetailLoaded: (assistantMessageId, toolCallId, detail) {
        // The message widget may have been disposed by the list while the
        // detail load was in flight; only skip when the whole page (and its
        // controller) is gone.
        if (!mounted) return;
        _controller.applyToolDetail(assistantMessageId, toolCallId, detail);
      },
      onContinueSubagent: _continueSubagentSession,
    );
  }

  /// In-place expandable todo plan dock above the composer. Renders nothing
  /// when no plan exists, all items are completed, or the plan is cleared.
  Widget _buildTodoPlanLiveDock() {
    return TodoPlanLiveDock(
      conversationId: _controller.currentConversation?.id,
      messages: _controller.messages,
      versionSelections: _controller.versionSelections,
      toolParts: _controller.toolParts,
      notifier: _controller.streamingContentNotifier,
      isRunning: _controller.isCurrentConversationLoading,
      clearPlan: _controller.clearTodoPlan,
    );
  }

  /// Queue dock state + handlers for the current conversation
  /// (docs/anybuff_queue_sendnow_import_plan.md §4.2). Renders nothing when
  /// the conversation has no queued items.
  Widget _buildMessageQueueDock() {
    final cid = _controller.currentConversation?.id;
    return MessageQueueDock(
      items: _controller.queueItemsFor(cid),
      paused: _controller.queuePausedFor(cid),
      runActive: _controller.isCurrentConversationLoading,
      teamActive: _controller.isAiTeamRunActiveFor(cid),
      onSendNow: (id) {
        if (cid != null) unawaited(_controller.steerQueuedMessage(cid, id));
      },
      onRemove: (id) {
        if (cid != null) _controller.removeQueuedMessage(cid, id);
      },
      onPromote: (id) {
        if (cid != null) _controller.promoteQueuedMessage(cid, id);
      },
      onEdit: (id, text) {
        if (cid != null) _controller.updateQueuedMessageText(cid, id, text);
      },
      onResume: () {
        if (cid != null) unawaited(_controller.resumeQueue(cid));
      },
    );
  }

  ChatInputData _consumeSubagentSession(ChatInputData data) {
    final sessionId = _pendingSubagentSessionId;
    final profileId = _pendingSubagentProfileId;
    _pendingSubagentSessionId = null;
    _pendingSubagentProfileId = null;
    if (sessionId == null || profileId == null) return data;
    final mention = parseSubagentMention(data.text);
    if (mention == null || mention.profileId != profileId) return data;
    return data.copyWith(
      subagentSessionId: sessionId,
      subagentSessionProfileId: profileId,
    );
  }

  void _continueSubagentSession(String profileId, String sessionId) {
    _pendingSubagentSessionId = sessionId;
    _pendingSubagentProfileId = profileId;
    _mediaController.insertSubagentMention(profileId);
  }

  Widget _buildChatInputBar(BuildContext context, {required bool isTablet}) {
    final contextCheckpoints = _controller.currentConversation == null
        ? const <ContextCheckpoint>[]
        : _controller.getContextCheckpoints(
            _controller.currentConversation!.id,
          );
    final hasActiveContextCheckpoint = contextCheckpoints.any(
      (checkpoint) => checkpoint.isActive,
    );
    final hasContextCheckpoints = contextCheckpoints.any(
      (checkpoint) => checkpoint.isManageable,
    );
    return ChatInputSection(
      inputBarKey: _inputBarKey,
      inputFocus: _inputFocus,
      inputController: _inputController,
      mediaController: _mediaController,
      conversationId: _controller.currentConversation?.id ?? '',
      isTablet: isTablet,
      isLoading: _controller.isCurrentConversationLoading,
      contextUsage: _controller.contextUsage,
      conversationCost: _controller.conversationCost,
      isToolModel: _controller.isToolModel,
      isReasoningModel: _controller.isReasoningModel,
      isReasoningEnabled: _controller.isReasoningEnabled,
      onMore: _toggleTools,
      onSelectModel: () => showModelSelectSheet(context),
      onLongPressSelectModel: () {
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const ProvidersPage()));
      },
      onOpenAddons: () {
        _mediaController.dismissAutocomplete();
        // The Add-ons menu replaces the old MCP-only button: MCP server
        // selection, the write_todos / ask_user toggles and Self-Review all
        // live here (2026-11-10). The plan sheet is opened from the live dock.
        final a = context.read<AssistantProvider>().currentAssistant;
        if (PlatformUtils.isDesktop) {
          showAddonsPopover(
            context,
            anchorKey: _inputBarKey,
            assistantId: a?.id,
            onDelegateProfile: _mediaController.insertSubagentMention,
          );
        } else {
          showAddonsSheet(
            context,
            assistantId: a?.id,
            onDelegateProfile: _mediaController.insertSubagentMention,
          );
        }
      },
      onLongPressAddons: () {
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const McpPage()));
      },
      onOpenSearch: _openSearchSettings,
      onConfigureReasoning: () async {
        final settings = context.read<SettingsProvider>();
        final assistantProvider = context.read<AssistantProvider>();
        final assistant = context.read<AssistantProvider>().currentAssistant;
        final provider =
            assistant?.chatModelProvider ?? settings.currentModelProvider;
        final model = assistant?.chatModelId ?? settings.currentModelId;
        final result = await _openReasoningSettings(
          initialBudget: assistant?.thinkingBudget ?? settings.thinkingBudget,
          modelProvider: provider,
          modelId: model,
        );
        if (result == null || !mounted) return;
        if (assistant != null) {
          final updated = result.value == null
              ? assistant.copyWith(clearThinkingBudget: true)
              : assistant.copyWith(thinkingBudget: result.value);
          await assistantProvider.updateAssistant(updated);
        } else {
          await settings.setThinkingBudget(result.value);
        }
      },
      onSend: (data) {
        _controller.sendMessage(_consumeSubagentSession(data));
        _inputController.clear();
        if (PlatformUtils.isMobile) {
          _controller.dismissKeyboard();
        } else {
          _inputFocus.requestFocus();
        }
      },
      onQueue: (data) {
        // Queue routes through the same sendMessage entry; the controller
        // enqueues while the conversation is generating (F8).
        _controller.sendMessage(_consumeSubagentSession(data));
        _inputController.clear();
        if (PlatformUtils.isMobile) {
          _controller.dismissKeyboard();
        } else {
          _inputFocus.requestFocus();
        }
      },
      onSendNow: (text) {
        _controller.sendNow(text);
        _inputController.clear();
        if (PlatformUtils.isMobile) {
          _controller.dismissKeyboard();
        } else {
          _inputFocus.requestFocus();
        }
      },
      sendNowTeamBlocked: _controller.isAiTeamRunActiveFor(
        _controller.currentConversation?.id,
      ),
      onStop: _controller.cancelStreaming,
      onQuickPhrase: _showQuickPhraseMenu,
      onLongPressQuickPhrase: () {
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const QuickPhrasesPage()));
      },
      onToggleOcr: () async {
        final sp = context.read<SettingsProvider>();
        await sp.setOcrEnabled(!sp.ocrEnabled);
      },
      onPickCamera: _controller.onPickCamera,
      onPickPhotos: _controller.onPickPhotos,
      onUploadFiles: _controller.onPickFiles,
      onSketch: _controller.onSketch,
      onAnnotateImage: _controller.onAnnotateImage,
      onToggleInstructionInjection: _openInstructionInjectionPopover,
      onOpenSkills: _openSkillsMenu,
      onRequestRefreshSkills: () => unawaited(_refreshAutocompleteSkills()),
      onLongPressInstruction: _showInstructionPromptSheet,
      onVoiceChat: _startVoiceChat,
      onToggleAiTeam: _openAiTeamSettings,
      onClearContext: _controller.clearContext,
      contextIsolated: _controller.isContextIsolated,
      hasActiveContextCheckpoint: hasActiveContextCheckpoint,
      hasContextCheckpoints: hasContextCheckpoints,
      onCompressContext: _handleDesktopCompressContext,
      onOpenContextManagement: _showContextManagementSheet,
      onOpenContextCheckpoints: _showDesktopContextCheckpointsDialog,
      onRefreshContextUsage: _controller.refreshContextUsage,
      isDictating: _controller.isDictating,
      dictationPaused: _controller.dictationPaused,
      isTranscribing: _controller.isTranscribing,
      onStartDictation: _controller.startDictation,
      onStopDictation: _controller.stopDictation,
      onToggleDictationPause: _controller.toggleDictationPause,
      isEditing: _controller.editingMessage != null,
      onCancelEdit: _controller.cancelEditingMessage,
    );
  }

  Widget _buildSelectionToolbarOverlay() {
    return Align(
      alignment: Alignment.bottomCenter,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 122),
          child: AnimatedSelectionBar(
            visible: _controller.selecting,
            child: SelectionToolbar(
              onCancel: _controller.cancelSelection,
              onConfirm: _controller.confirmSelection,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openMiniMap() async {
    final collapsed = _controller.collapseVersions(_controller.messages);
    final selectedId = await showMiniMapPopover(
      context,
      anchorKey: _scrollMiniMapKey,
      messages: collapsed,
    );
    if (!mounted) return;
    if (selectedId != null && selectedId.isNotEmpty) {
      await _controller.scrollToMessageId(selectedId);
    }
  }

  Widget _buildScrollButtons() {
    return Builder(
      builder: (context) {
        final showSetting = context
            .watch<SettingsProvider>()
            .showMessageNavButtons;
        if (!showSetting || _controller.messages.isEmpty) {
          return const SizedBox.shrink();
        }
        return ScrollNavButtonsPanel(
          visible: _controller.scrollCtrl.showNavButtons,
          miniMapKey: _scrollMiniMapKey,
          miniMapTooltip: AppLocalizations.of(context)!.miniMapTooltip,
          onOpenMiniMap: _openMiniMap,
          bottomOffset: _controller.inputBarHeight + 12,
          onScrollToTop: _controller.scrollToTop,
          onPreviousMessage: _controller.jumpToPreviousQuestion,
          onNextMessage: _controller.jumpToNextQuestion,
          onScrollToBottom: _controller.forceScrollToBottom,
        );
      },
    );
  }

  Widget _wrapWithDropTarget(Widget child) {
    if (!_controller.isDesktopPlatform) return child;
    return DropTarget(
      onDragEntered: (_) {
        _controller.setDragHovering(true);
      },
      onDragExited: (_) {
        _controller.setDragHovering(false);
      },
      onDragDone: (details) async {
        _controller.setDragHovering(false);
        try {
          final files = details.files;
          await _controller.onFilesDroppedDesktop(files);
        } catch (_) {}
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          child,
          if (_controller.isDragHovering)
            IgnorePointer(
              child: Container(
                color: Colors.black.withOpacity(0.12),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface
                          .withOpacity(0.95),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.primary
                            .withOpacity(0.4),
                        width: 2,
                      ),
                    ),
                    child: Text(
                      AppLocalizations.of(context)!.homePageDropToUpload,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ============================================================================
  // Helpers
  // ============================================================================

  void _openSearchSettings() {
    _mediaController.dismissAutocomplete();
    if (PlatformUtils.isDesktop) {
      showDesktopSearchProviderPopover(context, anchorKey: _inputBarKey);
    } else {
      showSearchSettingsSheet(context);
    }
  }

  Future<ReasoningBudgetSelection?> _openReasoningSettings({
    required int? initialBudget,
    required String? modelProvider,
    required String? modelId,
  }) async {
    if (PlatformUtils.isDesktop) {
      return showDesktopReasoningBudgetPopover(
        context,
        anchorKey: _inputBarKey,
        initialBudget: initialBudget,
        modelProvider: modelProvider,
        modelId: modelId,
      );
    } else {
      return showReasoningBudgetSheet(
        context,
        initialBudget: initialBudget,
        modelProvider: modelProvider,
        modelId: modelId,
      );
    }
  }

  Future<void> _showQuickPhraseMenu() async {
    _mediaController.dismissAutocomplete();
    final ap = context.read<AssistantProvider>();
    final provider = context.read<QuickPhraseProvider>();
    final assistant = ap.currentAssistant;
    final phrases = [
      ...provider.globalPhrases,
      if (assistant != null) ...provider.getForAssistant(assistant.id),
    ];

    if (PlatformUtils.isDesktop) {
      final selected = await showDesktopQuickPhrasePopover(
        context,
        anchorKey: _inputBarKey,
        phrases: phrases,
      );
      if (selected != null) {
        _controller.handleQuickPhraseSelection(selected);
      }
    } else {
      final RenderBox? box =
          _inputBarKey.currentContext?.findRenderObject() as RenderBox?;
      final Offset position = box?.localToGlobal(Offset.zero) ?? Offset.zero;

      final selected = await showQuickPhraseMenu(
        context: context,
        phrases: phrases,
        position: position,
      );
      if (selected != null) {
        _controller.handleQuickPhraseSelection(selected);
      }
    }
  }

  void _openInstructionInjectionPopover() async {
    _mediaController.dismissAutocomplete();
    final ap = context.read<AssistantProvider>();
    final assistantId = ap.currentAssistant?.id;
    final provider = context.read<InstructionInjectionProvider>();
    if (provider.items.isEmpty) {
      await provider.initialize();
    }
    final items = provider.items;

    if (PlatformUtils.isDesktop) {
      showDesktopInstructionInjectionPopover(
        context,
        anchorKey: _inputBarKey,
        items: items,
        assistantId: assistantId,
      );
    } else {
      showInstructionInjectionSheet(context, assistantId: assistantId);
    }
  }

  void _showInstructionPromptSheet() {
    showInstructionPromptSheet(context);
  }

  /// Agent Skills menu: refresh the global scan, merge the current
  Future<String?> _resolveCurrentWorkspacePath() async {
    final conv = _controller.currentConversation;
    if (conv == null) return null;
    try {
      final settings = context.read<SettingsProvider>();
      final assistant = context.read<AssistantProvider>().currentAssistant;
      final chatService = context.read<ChatService>();
      final resolution = await WorkspaceResolver.resolve(
        conversation: conv,
        project: assistant,
        conversationConfig: chatService.getConversationWorkspaceConfig(conv.id),
        defaultConfig: settings.defaultWorkspaceConfig,
      );
      return resolution.path;
    } catch (_) {
      return null;
    }
  }

  Future<void> _refreshAutocompleteSkills() async {
    if (!mounted) return;
    final seq = ++_autocompleteSkillsRefreshSeq;
    final expectedConvId = _controller.currentConversation?.id;
    final provider = context.read<SkillsProvider>();
    final workspacePath = await _resolveCurrentWorkspacePath();
    if (!mounted ||
        seq != _autocompleteSkillsRefreshSeq ||
        _controller.currentConversation?.id != expectedConvId) {
      return;
    }
    await provider.refreshForWorkspace(workspacePath);
  }

  /// Refreshes global skills, merges the active
  /// conversation's project skills, show the platform-appropriate picker and
  /// insert `/skill <name> ` at the cursor (PLAN_AGENT_SKILLS.md §8.4).
  Future<void> _openSkillsMenu() async {
    _mediaController.dismissAutocomplete();
    final provider = context.read<SkillsProvider>();
    await provider.refresh();
    if (!mounted) return;

    final workspacePath = await _resolveCurrentWorkspacePath();
    if (!mounted) return;

    final skills =
        provider.skillsForContext(workspacePath).values.toList(growable: false)
          ..sort((a, b) => a.name.compareTo(b.name));
    if (skills.isEmpty || !mounted) return;

    SkillDefinition? selected;
    if (PlatformUtils.isDesktop) {
      selected = await showDesktopSkillsPopover(
        context,
        anchorKey: _mediaController.composerAnchorKey ?? _inputBarKey,
        skills: skills,
      );
    } else {
      selected = await showSkillsSheet(context, skills: skills);
    }
    if (selected == null || !mounted) return;
    _insertSkillToken(selected.name);
  }

  /// Inserts `/skill <name> ` at the current selection (same pattern as
  /// [_handleProcessText]).
  void _insertSkillToken(String name) {
    final token = '/skill $name ';
    final current = _inputController.text;
    final selection = _inputController.selection;
    final start = (selection.start >= 0 && selection.start <= current.length)
        ? selection.start
        : current.length;
    final end =
        (selection.end >= 0 &&
            selection.end <= current.length &&
            selection.end >= start)
        ? selection.end
        : start;
    final next = current.replaceRange(start, end, token);
    _inputController.value = _inputController.value.copyWith(
      text: next,
      selection: TextSelection.collapsed(offset: start + token.length),
      composing: TextRange.empty,
    );
    _inputFocus.requestFocus();
  }

  void _openAiTeamSettings() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const AiTeamPage()));
  }

  void _toggleTools(List<DesktopContextMenuItem>? overflowItems) {
    if (PlatformUtils.isDesktop) {
      // Narrow desktop: the right-side `+` used to be a no-op. Open the same
      // tools sheet in a dialog; tile callbacks stay null so Sketch / Upload
      // appear once as overflow rows (deduplicated by label).
      final a = context.read<AssistantProvider>().currentAssistant;
      final l10n = AppLocalizations.of(context)!;
      final items = <DesktopContextMenuItem>[...?overflowItems];
      void addIfAbsent(DesktopContextMenuItem item) {
        if (items.any((e) => e.label == item.label)) return;
        items.add(item);
      }

      addIfAbsent(
        DesktopContextMenuItem(
          icon: Lucide.Pencil,
          label: l10n.sketchTooltip,
          onTap: _controller.onSketch,
        ),
      );
      addIfAbsent(
        DesktopContextMenuItem(
          icon: Lucide.Paperclip,
          label: l10n.bottomToolsSheetUpload,
          onTap: _controller.onPickFiles,
        ),
      );
      showDialog<void>(
        context: context,
        builder: (_) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 48,
          ),
          child: BottomToolsSheet(overflowItems: items, assistantId: a?.id),
        ),
      );
      return;
    }
    final a = context.read<AssistantProvider>().currentAssistant;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BottomToolsSheet(
        overflowItems: overflowItems,
        onCamera: _controller.onPickCamera,
        onPhotos: _controller.onPickPhotos,
        onSketch: _controller.onSketch,
        onUpload: _controller.onPickFiles,
        assistantId: a?.id,
      ),
    );
  }

  Map<String, TranslationUiState> _buildTranslationUiStates() {
    // Map controller translation data to UI states
    return _controller.translations.map((key, value) {
      return MapEntry(
        key,
        TranslationUiState(
          expanded: value.expanded,
          onToggle: () => _controller.toggleTranslation(key),
        ),
      );
    });
  }

  Future<void> _handleDeleteMessage(
    BuildContext context,
    ChatMessage message,
    Map<String, List<ChatMessage>> byGroup,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final chatService = context.read<ChatService>();
    final videoPair = chatService.findVideoTurnPair(message.id);
    // Confirm dialog
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          videoPair != null
              ? l10n.videoJobDeleteTitle
              : l10n.homePageDeleteMessage,
        ),
        content: Text(
          videoPair != null
              ? l10n.videoJobDeleteBody
              : l10n.homePageDeleteMessageConfirm,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.homePageCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text(l10n.homePageDelete),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    if (videoPair != null) {
      await _controller.deleteVideoTurnByMessageId(message.id);
      return;
    }
    await _controller.deleteMessage(message: message, byGroup: byGroup);
  }

  Future<void> _loadVideoPrompt(VideoGenerationUIPart part) async {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    final settings = context.read<SettingsProvider>();
    final cfg = settings.providerConfigs[part.providerKey];
    final caps = cfg == null
        ? null
        : VideoModelRegistry.capabilitiesFor(cfg, part.modelId);
    if (cfg == null || !cfg.enabled || caps == null) {
      showAppSnackBar(
        context,
        message: l10n.videoModelUnavailable,
        type: NotificationType.warning,
      );
      return;
    }
    var missing = 0;
    bool hasPath(String? path) => path != null && path.isNotEmpty;
    final first = part.inputRoles
        .where((i) => i.role == VideoSourceRole.firstFrame)
        .map((i) => i.path)
        .cast<String?>()
        .firstWhere(hasPath, orElse: () => null);
    final last = part.inputRoles
        .where((i) => i.role == VideoSourceRole.lastFrame)
        .map((i) => i.path)
        .cast<String?>()
        .firstWhere(hasPath, orElse: () => null);
    final refs = <String>[];
    for (final input in part.inputRoles) {
      if (input.role != VideoSourceRole.referenceImage) continue;
      if (await File(input.path).exists()) {
        refs.add(input.path);
      } else {
        missing++;
      }
    }
    String? firstExisting;
    if (first != null) {
      if (await File(first).exists()) {
        firstExisting = first;
      } else {
        missing++;
      }
    }
    String? lastExisting;
    if (last != null) {
      if (await File(last).exists()) {
        lastExisting = last;
      } else {
        missing++;
      }
    }
    final mode = switch (part.options.mode) {
      'frames' => VideoInputMode.frames,
      'references' => VideoInputMode.references,
      _ => VideoInputMode.textToVideo,
    };
    final conversationId = _controller.currentConversation?.id ?? '';
    final draft = VideoComposerDraft(
      mode: mode,
      aspectRatio: part.options.aspectRatio,
      durationSec: part.options.durationSec,
      resolution: part.options.resolution,
      firstFramePath: firstExisting,
      lastFramePath: lastExisting,
      referencePaths: refs,
    ).normalize(caps);
    VideoComposerDraftStore.instance.save(
      VideoComposerDraftStore.instance.keyOf(
        conversationId,
        part.providerKey,
        part.modelId,
      ),
      draft,
    );
    // Switch active model first so the composer re-enters video mode and
    // loads the seeded draft (not the other way around).
    final ap = context.read<AssistantProvider>();
    final assistant = ap.currentAssistant;
    if (assistant != null) {
      await ap.updateAssistant(
        assistant.copyWith(
          chatModelProvider: part.providerKey,
          chatModelId: part.modelId,
        ),
      );
    } else {
      await settings.setCurrentModel(part.providerKey, part.modelId);
    }
    if (!mounted) return;
    _inputController.text = part.prompt;
    _inputController.selection = TextSelection.collapsed(
      offset: _inputController.text.length,
    );
    if (missing > 0) {
      showAppSnackBar(
        context,
        message: l10n.videoJobMissingSources(missing),
        type: NotificationType.warning,
      );
    }
  }

  void _showContextManagementSheet() async {
    final cs = Theme.of(context).colorScheme;
    final pageContext = context;
    final l10n = AppLocalizations.of(context)!;
    final assistantProvider = context.read<AssistantProvider>();
    final conversation = _controller.currentConversation;
    final assistant = conversation?.assistantId == null
        ? assistantProvider.currentAssistant
        : assistantProvider.getById(conversation!.assistantId!);
    // The refresh row is a reference-subsystem action; hide it for assistants
    // that never build a directory instead of offering a no-op.
    final recentChatsEnabled =
        conversation != null && assistant?.enableRecentChatsReference == true;
    // Refresh first so the usage header does not pop in after the sheet opens.
    // `refreshContextUsage` guards internally and never throws, so a failed
    // estimate can never keep this sheet from opening.
    await _controller.refreshContextUsage();
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            return SafeArea(
              top: false,
              child: ContextManagementSheet(
                contextUsage: _controller.contextUsage,
                conversationCost: _controller.conversationCost,
                contextUsageRunning: _controller.isCurrentConversationLoading,
                onRefreshRecentChats: !recentChatsEnabled
                    ? null
                    : () async {
                        Navigator.of(ctx).maybePop();
                        final cleared = await _controller
                            .refreshRecentChatsSnapshot();
                        if (!pageContext.mounted || !cleared) return;
                        showAppSnackBar(
                          pageContext,
                          message: l10n.contextManagementRefreshRecentChatsDone,
                          type: NotificationType.success,
                        );
                      },
                contextCheckpoints: _controller.currentConversation == null
                    ? const <ContextCheckpoint>[]
                    : _controller.getContextCheckpoints(
                        _controller.currentConversation!.id,
                      ),
                onEditCheckpoint: (checkpoint) {
                  Navigator.of(ctx).maybePop();
                  unawaited(_editCheckpointSummary(checkpoint));
                },
                onRestoreOriginalCheckpoint: (checkpoint) => unawaited(
                  _controller.editCheckpointSummary(
                    checkpoint.id,
                    checkpoint.originalSummary,
                  ),
                ),
                onRecompressCheckpoint: (checkpoint) {
                  Navigator.of(ctx).maybePop();
                  unawaited(
                    _showCompressContextOptions(recompressTarget: checkpoint),
                  );
                },
                onRevokeCheckpoint: (checkpoint) =>
                    unawaited(_controller.revokeCheckpoint(checkpoint.id)),
                onRestoreCheckpoint: (checkpoint) =>
                    unawaited(_controller.restoreCheckpoint(checkpoint.id)),
                onDeleteCheckpoint: (checkpoint) =>
                    unawaited(_confirmDeleteCheckpoint(checkpoint)),
                clearLabel: _controller.clearContextLabel(),
                clearDescription: _controller.clearContextDescription(),
                clearIcon: _controller.clearContextIcon(),
                onCompress: () async {
                  await Navigator.of(ctx).maybePop();
                  if (!mounted) return;
                  await _showCompressContextOptions();
                },
                onClear: () async {
                  Navigator.of(ctx).maybePop();
                  await _controller.clearContext();
                },
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showDesktopContextCheckpointsDialog() async {
    final conversation = _controller.currentConversation;
    if (conversation == null) return;
    await showDesktopContextCheckpointsDialog(
      context,
      listenable: _controller,
      checkpoints: () => _controller.getContextCheckpoints(conversation.id),
      onEdit: (checkpoint) => unawaited(_editCheckpointSummary(checkpoint)),
      onRestoreOriginal: (checkpoint) => unawaited(
        _controller.editCheckpointSummary(
          checkpoint.id,
          checkpoint.originalSummary,
        ),
      ),
      onRecompress: (checkpoint) =>
          unawaited(_showCompressContextOptions(recompressTarget: checkpoint)),
      onRevoke: (checkpoint) =>
          unawaited(_controller.revokeCheckpoint(checkpoint.id)),
      onRestore: (checkpoint) =>
          unawaited(_controller.restoreCheckpoint(checkpoint.id)),
      onDelete: (checkpoint) => unawaited(_confirmDeleteCheckpoint(checkpoint)),
    );
  }

  void _handleDesktopCompressContext() async {
    await _showCompressContextOptions();
  }

  Future<void> _showCompressContextOptions({
    ContextCheckpoint? recompressTarget,
  }) async {
    final convo = _controller.currentConversation;
    if (convo == null) return;
    // The planner's pending-tool guard and template preselection read full
    // tool events; preload them before opening the preview dialog.
    try {
      await _controller.chatService.ensureToolEventsLoaded(
        _controller.messages.map((m) => m.id),
      );
    } catch (_) {}
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    final settings = context.read<SettingsProvider>();
    final assistantProvider = context.read<AssistantProvider>();
    final assistant = convo.assistantId == null
        ? assistantProvider.currentAssistant
        : assistantProvider.getById(convo.assistantId!);
    final providerKey =
        settings.compressModelProvider ??
        assistant?.chatModelProvider ??
        settings.currentModelProvider;
    final modelId =
        settings.compressModelId ??
        assistant?.chatModelId ??
        settings.currentModelId;
    final conversationProvider =
        assistant?.chatModelProvider ?? settings.currentModelProvider;
    final conversationModel = assistant?.chatModelId ?? settings.currentModelId;
    final modelDiffers =
        providerKey != null &&
        modelId != null &&
        (providerKey != conversationProvider || modelId != conversationModel);
    var previewWindowTokens = 200000;
    if (providerKey != null && modelId != null) {
      try {
        previewWindowTokens = await _controller.compressionService
            .windowForModel(providerKey, modelId);
      } catch (_) {}
    }
    if (!mounted) return;
    final request = await showDialog<CompressContextRequest>(
      context: context,
      barrierDismissible: true,
      builder: (_) => CompressContextDialog(
        messages: _controller.messages,
        versionSelections: _controller.versionSelections,
        conversation: convo,
        checkpoints: _controller.getContextCheckpoints(convo.id),
        windowTokens: previewWindowTokens,
        estimateMessageTokens: (message) => estimateChatMessageTokensSafe(
          message,
          readToolEvents: _safeToolEvents,
        ),
        hasToolEvents: (message) => _safeToolEvents(message.id).isNotEmpty,
        readEvents: _safeToolEvents,
        isPendingTool: isPendingToolEvent,
        initialKeepTurns: settings.compressKeepTurns,
        initialTemplateId: settings.compressTemplateId,
        initialApplyToNewChat: settings.compressApplyToNewChat,
        modelLabel: providerKey == null || modelId == null
            ? null
            : '$providerKey · $modelId',
        modelDiffers: modelDiffers,
        recompressTarget: recompressTarget,
      ),
    );
    if (request == null || !mounted) return;

    if (recompressTarget == null) {
      unawaited(settings.setCompressKeepTurns(request.keepTurns));
      unawaited(settings.setCompressTemplateId(request.templateId));
      unawaited(settings.setCompressApplyToNewChat(request.applyToNewChat));
    }
    final outcome = await _controller.startCompression(
      keepTurns: request.keepTurns,
      templateId: request.templateId,
      focus: request.focus,
      applyToNewConversation: request.applyToNewChat,
      recompressTarget: request.recompressTarget,
    );
    if (!mounted) return;
    if (!outcome.ok) {
      if (outcome.errorKey == 'cancelled') return;
      showAppSnackBar(
        context,
        message: _compressionErrorMessage(l10n, outcome),
        type: NotificationType.error,
        duration: const Duration(seconds: 6),
      );
      return;
    }
    showAppSnackBar(
      context,
      message: outcome.warningKey == 'summary_too_large'
          ? l10n.compressContextWarningLarge
          : l10n.compressContextSuccess,
      type: outcome.warningKey == null
          ? NotificationType.success
          : NotificationType.warning,
      duration: const Duration(seconds: 4),
    );
  }

  List<Map<String, dynamic>> _safeToolEvents(String messageId) {
    try {
      return _controller.chatService.getToolEvents(messageId);
    } catch (_) {
      return const <Map<String, dynamic>>[];
    }
  }

  Future<void> _editCheckpointSummary(ContextCheckpoint checkpoint) async {
    final l10n = AppLocalizations.of(context)!;
    final controller = TextEditingController(text: checkpoint.summary);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.checkpointCardEdit),
        content: SizedBox(
          width: 520,
          child: TextField(
            controller: controller,
            minLines: 10,
            maxLines: 18,
            decoration: const InputDecoration(border: OutlineInputBorder()),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.homePageCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: Text(l10n.sideDrawerSave),
          ),
        ],
      ),
    );
    controller.dispose();
    final text = (updated ?? '').trim();
    if (text.isEmpty || text == checkpoint.summary) return;
    await _controller.editCheckpointSummary(checkpoint.id, text);
  }

  Future<void> _confirmDeleteCheckpoint(ContextCheckpoint checkpoint) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.checkpointCardDeleteConfirmTitle),
        content: Text(l10n.checkpointCardDeleteConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.homePageCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.checkpointCardDelete),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _controller.deleteCheckpoint(checkpoint.id);
    }
  }

  Widget _buildCompressionBanner() {
    final job = _controller.compressionJob;
    final starting = job == null && _controller.isCompressing;
    if (job == null && !starting) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
        decoration: BoxDecoration(
          color: cs.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: cs.primary.withValues(alpha: 0.2)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 15,
              height: 15,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: cs.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${l10n.compressJobBanner} · '
                '${_compressionStageText(l10n, job?.stage ?? 'preparing')}',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: AppFontWeights.medium,
                  color: cs.onSurface.withValues(alpha: 0.78),
                ),
              ),
            ),
            TextButton(
              onPressed: job == null
                  ? _controller.cancelCompression
                  : () => _controller.cancelCompressionFor(job.conversationId),
              child: Text(
                l10n.compressJobCancel,
                style: TextStyle(fontSize: 12, color: cs.error),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _compressionStageText(AppLocalizations l10n, String stage) {
  return switch (stage) {
    'preparing' => l10n.compressJobPreparing,
    'requesting' => l10n.compressJobRequesting,
    'retrying' => l10n.compressJobRetrying,
    'validating' => l10n.compressJobValidating,
    'applying' => l10n.compressJobApplying,
    'cancelled' => l10n.compressJobCancelled,
    _ => l10n.compressJobRequesting,
  };
}

String _compressionErrorMessage(
  AppLocalizations l10n,
  CompressionOutcome outcome,
) {
  final key = outcome.errorKey;
  return switch (key) {
    'no_messages' => l10n.compressContextNoMessages,
    'no_conversation' => l10n.compressContextNoConversation,
    'no_model' => l10n.compressContextNoModel,
    'generating' => l10n.compressContextGenerating,
    'ai_team_active' => l10n.compressContextAiTeam,
    'already_running' => l10n.compressContextAlreadyRunning,
    'no_range' || 'no_turns' => l10n.compressContextNoRange,
    'pending_tools' => l10n.compressContextPendingTools,
    'range_changed' || 'anchor_missing' => l10n.compressContextRangeChanged,
    'truncated' => l10n.compressContextEmptySummary,
    'empty' => l10n.compressContextEmptySummary,
    _ => '${l10n.compressContextFailed}: ${outcome.errorDetail ?? key ?? ''}',
  };
}

class CompressContextOptionsDialog extends StatefulWidget {
  const CompressContextOptionsDialog({super.key});

  @override
  State<CompressContextOptionsDialog> createState() =>
      _CompressContextOptionsDialogState();
}

class _CompressContextOptionsDialogState
    extends State<CompressContextOptionsDialog> {
  CompressContextLimitMode _mode = CompressContextLimitMode.start;
  late final TextEditingController _maxCharsController;
  String? _error;

  @override
  void initState() {
    super.initState();
    _maxCharsController = TextEditingController(
      text: CompressContextOptions.defaultMaxChars.toString(),
    );
  }

  @override
  void dispose() {
    _maxCharsController.dispose();
    super.dispose();
  }

  void _submit() {
    int? maxChars;
    if (_mode != CompressContextLimitMode.unlimited) {
      maxChars = int.tryParse(_maxCharsController.text.trim());
      if (maxChars == null || maxChars <= 0) {
        setState(() {
          _error = AppLocalizations.of(context)!.compressContextInvalidLimit;
        });
        return;
      }
    }

    Navigator.of(context)
        .pop(CompressContextOptions(mode: _mode, maxChars: maxChars));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final panelColor = isDark ? const Color(0xFF1C1C1E) : cs.surface;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SizedBox(
          width: double.infinity,
          child: Material(
            color: panelColor,
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Lucide.package2, size: 20, color: cs.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l10n.compressContextOptionsTitle,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: AppFontWeights.emphasis,
                            color: cs.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.compressContextOptionsDesc,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      color: cs.onSurface.withValues(alpha: 0.62),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _CompressModeSegmented(
                    mode: _mode,
                    onChanged: (mode) {
                      setState(() {
                        _mode = mode;
                        _error = null;
                      });
                    },
                  ),
                  if (_mode != CompressContextLimitMode.unlimited) ...[
                    const SizedBox(height: 10),
                    IosFormTextField(
                      label: l10n.compressContextMaxCharsLabel,
                      controller: _maxCharsController,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      selectAllOnFocus: true,
                      fieldWidth: 120,
                      onChanged: (_) {
                        if (_error != null) setState(() => _error = null);
                      },
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      _error!,
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.error,
                        fontWeight: AppFontWeights.medium,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _DialogActionButton(
                          label: l10n.homePageCancel,
                          onTap: () => Navigator.of(context).maybePop(),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _DialogActionButton(
                          label: l10n.compressContextStartButton,
                          primary: true,
                          onTap: _submit,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CompressModeSegmented extends StatelessWidget {
  const _CompressModeSegmented({required this.mode, required this.onChanged});

  final CompressContextLimitMode mode;
  final ValueChanged<CompressContextLimitMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Row(
      children: [
        Expanded(
          child: _SegmentButton(
            label: l10n.compressContextKeepStart,
            selected: mode == CompressContextLimitMode.start,
            onTap: () => onChanged(CompressContextLimitMode.start),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _SegmentButton(
            label: l10n.compressContextKeepRecent,
            selected: mode == CompressContextLimitMode.recent,
            onTap: () => onChanged(CompressContextLimitMode.recent),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _SegmentButton(
            label: l10n.compressContextUnlimited,
            selected: mode == CompressContextLimitMode.unlimited,
            onTap: () => onChanged(CompressContextLimitMode.unlimited),
          ),
        ),
      ],
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selectedBg = isDark
        ? cs.primary.withValues(alpha: 0.22)
        : cs.primary.withValues(alpha: 0.12);
    final baseBg = isDark ? Colors.white10 : const Color(0xFFF2F3F5);

    return IosCardPress(
      baseColor: selected ? selectedBg : baseBg,
      borderRadius: BorderRadius.circular(10),
      pressedScale: 0.98,
      onTap: onTap,
      haptics: false,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              fontSize: 13,
              fontWeight: AppFontWeights.emphasis,
              color: selected
                  ? cs.primary
                  : cs.onSurface.withValues(alpha: 0.78),
            ),
          ),
        ),
      ),
    );
  }
}

class _DialogActionButton extends StatelessWidget {
  const _DialogActionButton({
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final base = primary
        ? cs.primary
        : (isDark ? Colors.white10 : const Color(0xFFF2F3F5));

    return IosCardPress(
      baseColor: base,
      borderRadius: BorderRadius.circular(11),
      pressedScale: 0.98,
      onTap: onTap,
      haptics: false,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              fontSize: 14,
              fontWeight: AppFontWeights.emphasis,
              color: primary ? cs.onPrimary : cs.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
