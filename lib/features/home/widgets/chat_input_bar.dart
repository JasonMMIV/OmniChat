import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import 'dart:ui' as ui;
import 'dart:math' as math;

import '../../../theme/design_tokens.dart';
import '../../../icons/lucide_adapter.dart';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../../l10n/app_localizations.dart';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

import '../../../shared/responsive/breakpoints.dart';

import 'dart:async';
import 'dart:typed_data';

import 'dart:io';

import '../../../core/models/chat_input_data.dart';
import '../../../core/models/skill.dart';
import '../../../core/services/agent/subagent.dart';
import '../../../core/services/agent/subagent_profiles.dart';
import '../../../core/services/chat/chat_service.dart';
import '../../../core/services/chat/conversation_mentions.dart';
import '../../../core/services/chat/turn_queue/send_gate.dart';
import '../../../utils/clipboard_images.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/providers/assistant_provider.dart';
import '../../../core/services/search/search_service.dart';
import '../../../core/services/api/builtin_tools.dart';
import '../../../core/services/api/chat_api_service.dart';
import '../../../core/services/api/attachment_kind.dart';
import '../../../shared/widgets/audio_clip_player.dart';
import '../../../utils/sandbox_path_resolver.dart';
import '../../../utils/brand_assets.dart';
import '../../../shared/widgets/ios_tactile.dart';
import '../../../utils/app_directories.dart';

import 'package:super_clipboard/super_clipboard.dart';

import '../../../desktop/desktop_context_menu.dart';
import '../../../core/services/haptics.dart';
import '../utils/chat_input_button_catalog.dart';
import '../utils/composer_autocomplete.dart';
import '../../../core/services/pricing/conversation_cost_summary.dart';
import '../../../core/services/video/video_model_capabilities.dart';
import '../models/video_composer_draft.dart';
import '../services/context_usage_service.dart';
import 'composer_autocomplete_menu.dart';
import 'context_usage_ring.dart';

// Desktop context menu actions for right-click on the input field
enum _DesktopTextMenuAction { paste, cut, copy, selectAll }

class ChatInputBarController {
  _ChatInputBarState? _state;

  // Attachments that arrived before the input bar was bound (cold start):
  // drop them on bind instead of silently discarding them.
  final List<String> _pendingImages = <String>[];
  final List<DocumentAttachment> _pendingFiles = <DocumentAttachment>[];

  void _bind(_ChatInputBarState s) {
    _state = s;
    // Bound from initState: append straight to the state's lists instead of
    // calling setState before the first build.
    if (_pendingImages.isNotEmpty) {
      s._images.addAll(_pendingImages);
      _pendingImages.clear();
    }
    if (_pendingFiles.isNotEmpty) {
      s._docs.addAll(_pendingFiles);
      _pendingFiles.clear();
    }
  }

  void _unbind(_ChatInputBarState s) {
    if (identical(_state, s)) _state = null;
  }

  void addImages(List<String> paths) {
    if (_state != null) {
      _state!._addImages(paths);
    } else {
      _pendingImages.addAll(paths);
    }
  }

  void clearImages() {
    _pendingImages.clear();
    _state?._clearImages();
  }

  void addFiles(List<DocumentAttachment> docs) {
    if (_state != null) {
      _state!._addFiles(docs);
    } else {
      _pendingFiles.addAll(docs);
    }
  }

  void clearFiles() {
    _pendingFiles.clear();
    _state?._clearFiles();
  }

  /// 目前輸入列的圖片路徑（唯讀快照）。
  List<String> get imagePaths =>
      List<String>.unmodifiable(_state?._images ?? _pendingImages);

  /// 以新檔替換第 [index] 張圖片；索引失效時 no-op。
  void replaceImageAt(int index, String newPath) {
    final s = _state;
    if (s == null) return;
    s._replaceImageAt(index, newPath);
  }

  /// Insert `@<profileId> ` at the cursor. Used by the Add-ons subagent menu
  /// and by the delegated-result Continue action.
  void insertSubagentMention(String profileId) {
    final id = profileId.trim();
    if (id.isEmpty) return;
    _state?._insertSubagentMention(id);
  }

  /// Dismisses the active `/` or `@` autocomplete overlay (e.g. before
  /// opening another composer popover).
  void dismissAutocomplete() => _state?._dismissAutocomplete();

  /// Anchor key wrapping the frosted-glass composer capsule (inside
  /// `ChatInputBar`'s outer padding), allowing full-width floating popovers
  /// (such as the desktop Skills popover) to align 1:1 with the input capsule.
  GlobalKey? get composerAnchorKey => _state?._composerAnchorKey;

  /// Whether the composer currently holds an audio attachment. Lets the
  /// parent resolve the (non-trivial) audio policy only when it matters.
  bool get hasAudioAttachments {
    final docs = <DocumentAttachment>[...?_state?._docs, ..._pendingFiles];
    return docs.any(
      (d) => attachmentKindFor(d.mime, d.fileName) == AttachmentKind.audio,
    );
  }

  /// Whether the composer currently holds a video attachment. Lets the parent
  /// resolve the native-video policy only when it matters.
  bool get hasVideoAttachments {
    final docs = <DocumentAttachment>[...?_state?._docs, ..._pendingFiles];
    return docs.any(
      (d) => attachmentKindFor(d.mime, d.fileName) == AttachmentKind.video,
    );
  }
}

class ChatInputBar extends StatefulWidget {
  const ChatInputBar({
    super.key,
    this.onSend,
    this.onQueue,
    this.onSendNow,
    this.sendNowTeamBlocked = false,
    this.onStop,
    this.onSelectModel,
    this.onLongPressSelectModel,
    this.onOpenAddons,
    this.onLongPressAddons,
    this.onToggleSearch,
    this.onOpenSearch,
    this.onMore,
    this.onConfigureReasoning,
    this.moreOpen = false,
    this.focusNode,
    this.modelIcon,
    this.controller,
    this.mediaController,
    this.loading = false,
    this.reasoningActive = false,
    this.supportsReasoning = true,
    this.addonsActive = false,
    this.searchEnabled = false,
    this.onPickCamera,
    this.onPickPhotos,
    this.onUploadFiles,
    this.onSketch,
    this.onAnnotateImage,
    this.onToggleInstructionInjection,
    this.onOpenSkills,
    this.onClearContext,
    this.contextIsolated = false,
    this.hasActiveContextCheckpoint = false,
    this.hasContextCheckpoints = false,
    this.onCompressContext,
    this.onOpenContextManagement,
    this.onOpenContextCheckpoints,
    this.onRefreshContextUsage,
    this.onLongPressInstruction,
    this.onVoiceChat,
    this.instructionInjectionActive = false,
    this.onToggleAiTeam,
    this.aiTeamActive = false,
    this.showMoreButton = true,
    this.showQuickPhraseButton = false,
    this.onQuickPhrase,
    this.onLongPressQuickPhrase,
    this.showOcrButton = false,
    this.ocrActive = false,
    this.onToggleOcr,
    this.isDictating = false,
    this.dictationPaused = false,
    this.isTranscribing = false,
    this.onStartDictation,
    this.onStopDictation,
    this.onToggleDictationPause,
    this.isEditing = false,
    this.onCancelEdit,
    this.audioInputSupported = true,
    this.videoInputSupported = true,
    this.contextUsage,
    this.conversationCost,
    this.autocompleteSkills = const <SkillDefinition>[],
    this.onRequestRefreshSkills,
    this.videoCapabilities,
    this.videoProviderKey,
    this.videoModelId,
    this.videoConversationId = '',
  });

  final ValueChanged<ChatInputData>? onSend;

  /// Non-null when the active model is a video-output model. The composer
  /// switches to a simplified video mode (prompt + typed image roles +
  /// ratio/duration/resolution) and sends through the video job pipeline.
  final VideoModelCapabilities? videoCapabilities;
  final String? videoProviderKey;
  final String? videoModelId;
  final String videoConversationId;

  /// Queue: enqueues the full composer input (text + attachments) for the
  /// running turn. Shown while [loading] with queueable input (§3.2).
  final ValueChanged<ChatInputData>? onQueue;

  /// Send now: injects the composer text into the running turn (pure text
  /// only; attachments and `/` commands fall back to the queue).
  final ValueChanged<String>? onSendNow;

  /// An AI Team run is active for the current conversation — Send now is
  /// blocked with the team hint (§3.2/§6.2 #10).
  final bool sendNowTeamBlocked;

  final VoidCallback? onStop;
  final VoidCallback? onSelectModel;
  final VoidCallback? onLongPressSelectModel;
  final VoidCallback? onOpenAddons;
  final VoidCallback? onLongPressAddons;
  final ValueChanged<bool>? onToggleSearch;
  final VoidCallback? onOpenSearch;
  final void Function(List<DesktopContextMenuItem>)? onMore;
  final VoidCallback? onConfigureReasoning;
  final bool moreOpen;
  final FocusNode? focusNode;
  final Widget? modelIcon;
  final TextEditingController? controller;
  final ChatInputBarController? mediaController;
  final bool loading;
  final bool reasoningActive;
  final bool supportsReasoning;

  /// Add-ons menu highlight: at least one capability in the menu is on — an
  /// MCP server selected for the active assistant, a built-in tool (write_todos
  /// / ask_user), or an Advanced Features entry (Subagents / Self-Review).
  /// (2026-11-10: the MCP button grew into the Add-ons menu.)
  final bool addonsActive;
  final bool searchEnabled;

  /// Context usage ring source; null = the ring feature is off here.
  final ValueListenable<ContextUsageSnapshot?>? contextUsage;

  /// Whole-conversation cost summary for the context menu header.
  final ValueListenable<ConversationCostSummary?>? conversationCost;
  final VoidCallback? onPickCamera;
  final VoidCallback? onPickPhotos;
  final VoidCallback? onUploadFiles;
  final VoidCallback? onSketch;
  final ValueChanged<int>? onAnnotateImage;
  final VoidCallback? onToggleInstructionInjection;
  final VoidCallback? onOpenSkills;
  final VoidCallback? onClearContext;

  /// Whether the context boundary currently sits at the tail — the next
  /// `onClearContext` tap RESTORES the earlier messages. Drives the
  /// context-management menu label/icon.
  final bool contextIsolated;
  final bool hasActiveContextCheckpoint;

  /// Whether the conversation has any active or revoked checkpoint worth
  /// managing. The desktop menu hides its checkpoint entry when this is false.
  final bool hasContextCheckpoints;
  final VoidCallback? onCompressContext;

  /// Opens the mobile context-management sheet when the narrow-layout usage
  /// ring is tapped. Null keeps the anchored menu fallback.
  final VoidCallback? onOpenContextManagement;

  /// Opens the desktop checkpoint manager. Kept separate from
  /// [onOpenContextManagement] so Windows never falls back to the mobile
  /// bottom sheet.
  final VoidCallback? onOpenContextCheckpoints;

  /// Recomputes the usage snapshot before the desktop anchored menu opens.
  final VoidCallback? onRefreshContextUsage;
  final VoidCallback? onLongPressInstruction;
  final VoidCallback? onVoiceChat;
  final bool instructionInjectionActive;
  final VoidCallback? onToggleAiTeam;
  final bool aiTeamActive;
  final bool showMoreButton;
  final bool showQuickPhraseButton;
  final VoidCallback? onQuickPhrase;
  final VoidCallback? onLongPressQuickPhrase;
  final bool showOcrButton;
  final bool ocrActive;
  final VoidCallback? onToggleOcr;
  final bool isDictating;
  final bool dictationPaused;

  /// 網路（批次）轉錄進行中：顯示轉寫狀態，停止鈕仍可結束並等最後一段。
  final bool isTranscribing;
  final VoidCallback? onStartDictation;
  final VoidCallback? onStopDictation;
  final VoidCallback? onToggleDictationPause;
  final bool isEditing;
  final VoidCallback? onCancelEdit;

  /// Whether the active model/provider can actually send audio attachments
  /// (capability + host policy + AI Team gate). Drives the composer warning
  /// chip; send-time stripping is independent.
  final bool audioInputSupported;

  /// Whether the active model/provider can send video attachments natively
  /// (capability + host policy + AI Team gate). Drives the video chip warning
  /// tooltip; send-time blocking is independent.
  final bool videoInputSupported;

  /// Cached skills (global + active workspace project skills) used by `/`
  /// autocomplete. Passed in from the parent so widgets/tests without a
  /// `SkillsProvider` in scope stay decoupled.
  final List<SkillDefinition> autocompleteSkills;

  /// Invoked once when the user starts typing `/` so project-only workspaces
  /// can discover skills on demand.
  final VoidCallback? onRequestRefreshSkills;

  @override
  State<ChatInputBar> createState() => _ChatInputBarState();
}

class _ChatInputBarState extends State<ChatInputBar>
    with WidgetsBindingObserver {
  late TextEditingController _controller;
  bool _isExpanded = false;
  bool get _showExpandButton =>
      _controller.text.split('\n').length > 2 || _controller.text.length > 100;
  bool _searchEnabled = false;
  final List<String> _images = <String>[]; // local file paths
  VideoComposerDraft? _videoDraft;
  String? _videoWarning;
  final List<DocumentAttachment> _docs =
      <DocumentAttachment>[]; // files to upload
  final Map<LogicalKeyboardKey, Timer?> _repeatTimers = {};
  static const Duration _repeatInitialDelay = Duration(milliseconds: 300);
  static const Duration _repeatPeriod = Duration(milliseconds: 35);
  // Anchor for the responsive overflow menu on the left action bar
  final GlobalKey _imageRatioAnchorKey = GlobalKey();
  final GlobalKey _leftOverflowAnchorKey = GlobalKey(
    debugLabel: 'left-overflow-anchor',
  );
  final GlobalKey _contextMgmtAnchorKey = GlobalKey(
    debugLabel: 'context-mgmt-anchor',
  );
  // The desktop menu captures its header when the dialog opens; this notifier
  // keeps the streaming pulse live instead of freezing the open-time bool.
  late final ValueNotifier<bool> _contextUsageRunning;
  bool _contextUsageRunningUpdateScheduled = false;
  // Suppress context menu briefly after app resume to avoid flickering
  bool _suppressContextMenu = false;
  bool _isPasting = false;
  bool _lastHasText = false;
  bool _lastShowExpandButton = false;
  SendNowBlockReason _lastSendNowBlockReason = SendNowBlockReason.none;
  late final ContentInsertionConfiguration _contentInsertionConfiguration =
      ContentInsertionConfiguration(
        onContentInserted: _handleInsertedContent,
        allowedMimeTypes: const [
          'image/png',
          'image/jpeg',
          'image/jpg',
          'image/gif',
          'image/webp',
        ],
      );

  // Composer `/` (Skills) and `@` (Subagents) autocomplete state
  final OverlayPortalController _autocompleteOverlayController =
      OverlayPortalController();
  final LayerLink _composerLayerLink = LayerLink();
  final GlobalKey _composerAnchorKey = GlobalKey(
    debugLabel: 'composer-autocomplete-anchor',
  );
  FocusNode? _ownedFocusNode;
  FocusNode? _wrappedFocusNode;
  FocusOnKeyEventCallback? _previousFocusOnKeyEvent;
  SettingsProvider? _settingsProvider;
  ComposerAutocompleteTrigger? _autocompleteTrigger;

  /// Conversation snapshot for the open `@conv:` menu. Recomputed once per
  /// composer sync so the keyboard count and the rendered rows can never
  /// disagree (and two providers are not read per rebuild).
  List<ConversationMentionInfo> _autocompleteConversations =
      const <ConversationMentionInfo>[];
  int _autocompleteIndex = 0;
  String? _dismissedAutocompleteKey;
  bool _slashRefreshRequested = false;
  bool _autocompleteSyncScheduled = false;

  FocusNode get _effectiveFocusNode =>
      widget.focusNode ?? (_ownedFocusNode ??= FocusNode());

  bool get _isComposingActive {
    final composing = _controller.value.composing;
    return composing.isValid && !composing.isCollapsed;
  }

  SendNowBlockReason _computeSendNowBlockReason() {
    return sendNowBlockReason(
      loading: widget.loading,
      text: _controller.text,
      imageCount: _images.length,
      documentCount: _docs.length,
      teamActive: widget.sendNowTeamBlocked,
    );
  }

  void _syncTextUiFlags({bool forceSetState = false}) {
    final hasText = _controller.text.trim().isNotEmpty;
    final showExpand = _showExpandButton;
    final reason = _computeSendNowBlockReason();
    final changed =
        forceSetState ||
        hasText != _lastHasText ||
        showExpand != _lastShowExpandButton ||
        reason != _lastSendNowBlockReason;
    _lastHasText = hasText;
    _lastShowExpandButton = showExpand;
    _lastSendNowBlockReason = reason;
    if (changed && mounted) {
      setState(() {});
    }
  }

  void _applyComposerEdit(TextEditingValue nextValue) {
    final focusContext = _effectiveFocusNode.context;
    final editable = focusContext?.findAncestorStateOfType<EditableTextState>();
    if (editable != null && editable.mounted) {
      editable.userUpdateTextEditingValue(
        nextValue,
        SelectionChangedCause.keyboard,
      );
      return;
    }
    _controller.value = nextValue;
  }

  // Instance method for onChanged to avoid recreating the callback on every build
  void _onTextChanged(String _) => _syncTextUiFlags();

  /// Receives images inserted by the soft keyboard (e.g. Gboard).
  void _handleInsertedContent(KeyboardInsertedContent content) {
    final format = switch (content.mimeType.toLowerCase()) {
      'image/png' => 'png',
      'image/jpeg' || 'image/jpg' => 'jpeg',
      'image/gif' => 'gif',
      'image/webp' => 'webp',
      _ => null,
    };
    final bytes = content.data;
    if (!mounted || format == null || bytes == null || bytes.isEmpty) return;
    unawaited(_saveKeyboardImage(format, bytes));
  }

  Future<void> _saveKeyboardImage(String format, Uint8List bytes) async {
    try {
      final dir = await AppDirectories.getUploadDirectory();
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      final ts = DateTime.now().millisecondsSinceEpoch;
      final ext = format.toLowerCase();
      final fileExt = ext == 'jpeg' ? 'jpg' : ext;
      String name = 'paste_$ts.$fileExt';
      String destPath = p.join(dir.path, name);
      if (await File(destPath).exists()) {
        name = 'paste_${ts}_${DateTime.now().microsecondsSinceEpoch}.$fileExt';
        destPath = p.join(dir.path, name);
      }
      await File(destPath).writeAsBytes(bytes, flush: true);
      if (!mounted) {
        try {
          await File(destPath).delete();
        } catch (_) {}
        return;
      }
      _addImages([destPath]);
    } catch (_) {}
  }

  bool get _isVideoMode => widget.videoCapabilities != null;

  String get _videoDraftKey => VideoComposerDraftStore.instance.keyOf(
    widget.videoConversationId,
    widget.videoProviderKey ?? '',
    widget.videoModelId ?? '',
  );

  VideoComposerDraft? _currentVideoDraft() {
    final caps = widget.videoCapabilities;
    if (caps == null) return null;
    return _videoDraft ??= VideoComposerDraftStore.instance
        .draftFor(
          conversationId: widget.videoConversationId,
          providerKey: widget.videoProviderKey ?? '',
          modelId: widget.videoModelId ?? '',
          caps: caps,
        )
        .normalize(caps);
  }

  void _saveVideoDraft(VideoComposerDraft draft) {
    final caps = widget.videoCapabilities;
    if (caps == null) return;
    final normalized = draft.normalize(caps);
    _videoDraft = normalized;
    VideoComposerDraftStore.instance.save(_videoDraftKey, normalized);
  }

  void _loadVideoDraftFromWidget() {
    final caps = widget.videoCapabilities;
    if (caps == null) {
      _videoDraft = null;
      _videoWarning = null;
      return;
    }
    var draft = VideoComposerDraftStore.instance
        .draftFor(
          conversationId: widget.videoConversationId,
          providerKey: widget.videoProviderKey ?? '',
          modelId: widget.videoModelId ?? '',
          caps: caps,
        )
        .normalize(caps);
    // Carry already attached images into the video roles when possible.
    if (_images.isNotEmpty && draft.rolePaths.isEmpty) {
      final res = VideoComposerImagePolicy.apply(
        current: draft,
        incomingPaths: List<String>.of(_images),
        caps: caps,
      );
      draft = res.draft.normalize(caps);
      _videoWarning = res.warnings.isNotEmpty ? res.warnings.first : null;
    }
    _videoDraft = draft;
    VideoComposerDraftStore.instance.save(_videoDraftKey, draft);
    _images
      ..clear()
      ..addAll(draft.rolePaths);
  }

  void _syncVideoAttachmentsFromDraft(VideoComposerDraft draft) {
    _images
      ..clear()
      ..addAll(draft.rolePaths);
  }

  void _showVideoWarning(String code) {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    final message = switch (code) {
      'video_input_not_supported' => l10n.videoImageNotSupported,
      'video_image_slot_full' => l10n.videoImageSlotFull,
      'video_reference_limit' => l10n.videoReferenceLimit,
      _ => l10n.videoSourceTooLarge,
    };
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(message)));
  }

  void _addImages(List<String> paths) {
    if (paths.isEmpty) return;
    if (_isVideoMode) {
      final caps = widget.videoCapabilities!;
      final current = _currentVideoDraft() ?? const VideoComposerDraft();
      final res = VideoComposerImagePolicy.apply(
        current: current,
        incomingPaths: paths,
        caps: caps,
      );
      _saveVideoDraft(res.draft);
      setState(() {
        _syncVideoAttachmentsFromDraft(res.draft.normalize(caps));
        _videoWarning = res.warnings.isNotEmpty ? res.warnings.first : null;
      });
      if (res.warnings.isNotEmpty) _showVideoWarning(res.warnings.first);
      return;
    }
    setState(() => _images.addAll(paths));
  }

  void _clearImages() {
    if (_isVideoMode) {
      final current = _currentVideoDraft() ?? const VideoComposerDraft();
      _saveVideoDraft(
        current.copyWith(
          clearFirstFrame: true,
          clearLastFrame: true,
          referencePaths: const <String>[],
        ),
      );
      _videoWarning = null;
    }
    setState(() => _images.clear());
  }

  void _addFiles(List<DocumentAttachment> docs) {
    if (docs.isEmpty) return;
    if (_isVideoMode) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(SnackBar(content: Text(l10n.videoDocumentNotSupported)));
      return;
    }
    setState(() => _docs.addAll(docs));
  }

  void _clearFiles() {
    setState(() => _docs.clear());
  }

  void _removeImageAt(int index) async {
    final path = _images[index];
    if (_isVideoMode) {
      final caps = widget.videoCapabilities!;
      var draft = _currentVideoDraft() ?? const VideoComposerDraft();
      if (draft.firstFramePath == path) {
        draft = draft.copyWith(clearFirstFrame: true);
      } else if (draft.lastFramePath == path) {
        draft = draft.copyWith(clearLastFrame: true);
      }
      final refs = List<String>.of(draft.referencePaths)..remove(path);
      draft = draft.copyWith(referencePaths: refs);
      _saveVideoDraft(draft);
      setState(() => _syncVideoAttachmentsFromDraft(draft.normalize(caps)));
    } else {
      setState(() => _images.removeAt(index));
    }
    // best-effort delete
    try {
      final f = File(path);
      if (await f.exists()) {
        await f.delete();
      }
    } catch (_) {}
  }

  void _replaceImageAt(int index, String newPath) {
    if (index < 0 || index >= _images.length) return;
    if (_images[index] == newPath) return;
    // Never delete the old file here: it may still be referenced by a sent
    // message or the turn queue (plan §12.3).
    if (_isVideoMode) {
      final caps = widget.videoCapabilities!;
      final old = _images[index];
      var draft = _currentVideoDraft() ?? const VideoComposerDraft();
      if (draft.firstFramePath == old) {
        draft = draft.copyWith(firstFramePath: newPath);
      } else if (draft.lastFramePath == old) {
        draft = draft.copyWith(lastFramePath: newPath);
      }
      final refs = draft.referencePaths
          .map((p) => p == old ? newPath : p)
          .toList(growable: false);
      draft = draft.copyWith(referencePaths: refs);
      _saveVideoDraft(draft);
      setState(() => _syncVideoAttachmentsFromDraft(draft.normalize(caps)));
      return;
    }
    setState(() => _images[index] = newPath);
  }

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? TextEditingController();
    _controller.addListener(_onComposerControllerChanged);
    _attachFocusNode(_effectiveFocusNode);
    widget.mediaController?._bind(this);
    _searchEnabled = widget.searchEnabled;
    _loadVideoDraftFromWidget();
    _lastHasText = _controller.text.trim().isNotEmpty;
    _lastShowExpandButton = _showExpandButton;
    _lastSendNowBlockReason = _computeSendNowBlockReason();
    _contextUsageRunning = ValueNotifier<bool>(widget.loading);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    SettingsProvider? nextSettings;
    try {
      nextSettings = context.read<SettingsProvider>();
    } catch (_) {}
    if (!identical(_settingsProvider, nextSettings)) {
      _settingsProvider?.removeListener(_onSettingsChanged);
      _settingsProvider = nextSettings;
      _settingsProvider?.addListener(_onSettingsChanged);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // Resetting focus on desktop interrupts Windows/macOS IMM32/TSF IME sessions.
    final isMobilePlatform =
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    if (!isMobilePlatform) return;

    // When app resumes from background, suppress context menu briefly to avoid flickering
    if (state == AppLifecycleState.resumed) {
      _suppressContextMenu = true;
      // Also unfocus to reset any stuck toolbar state
      _effectiveFocusNode.unfocus();
      // Re-enable context menu after a short delay
      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted) {
          setState(() => _suppressContextMenu = false);
        }
      });
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      // When going to background, hide any open toolbar
      _suppressContextMenu = true;
      _effectiveFocusNode.unfocus();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _repeatTimers.values.forEach((t) {
      try {
        t?.cancel();
      } catch (_) {}
    });
    _repeatTimers.clear();
    _controller.removeListener(_onComposerControllerChanged);
    _settingsProvider?.removeListener(_onSettingsChanged);
    _detachFocusNode();
    _ownedFocusNode?.dispose();
    widget.mediaController?._unbind(this);
    _contextUsageRunning.dispose();
    if (widget.controller == null) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ChatInputBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_contextUsageRunning.value != widget.loading &&
        !_contextUsageRunningUpdateScheduled) {
      // The open menu header listens to this notifier; notifying during the
      // build phase would mark the overlay element dirty mid-build.
      _contextUsageRunningUpdateScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _contextUsageRunningUpdateScheduled = false;
        if (!mounted) return;
        _contextUsageRunning.value = widget.loading;
      });
    }
    if (oldWidget.searchEnabled != widget.searchEnabled) {
      _searchEnabled = widget.searchEnabled;
    }
    if (!identical(oldWidget.controller, widget.controller)) {
      _controller.removeListener(_onComposerControllerChanged);
      if (oldWidget.controller == null) {
        _controller.dispose();
      }
      _controller = widget.controller ?? TextEditingController();
      _controller.addListener(_onComposerControllerChanged);
      _scheduleAutocompleteSync();
    }
    if (!identical(oldWidget.focusNode, widget.focusNode)) {
      _detachFocusNode();
      if (widget.focusNode != null && _ownedFocusNode != null) {
        _ownedFocusNode!.dispose();
        _ownedFocusNode = null;
      }
      _attachFocusNode(_effectiveFocusNode);
      _scheduleAutocompleteSync();
    }
    if (!identical(oldWidget.mediaController, widget.mediaController)) {
      oldWidget.mediaController?._unbind(this);
      widget.mediaController?._bind(this);
    }
    if (!identical(oldWidget.autocompleteSkills, widget.autocompleteSkills)) {
      _scheduleAutocompleteSync();
    }
    final videoSessionChanged =
        oldWidget.videoConversationId != widget.videoConversationId ||
        oldWidget.videoProviderKey != widget.videoProviderKey ||
        oldWidget.videoModelId != widget.videoModelId ||
        oldWidget.videoCapabilities != widget.videoCapabilities;
    if (videoSessionChanged) {
      _loadVideoDraftFromWidget();
      _scheduleAutocompleteSync();
    }
  }

  String _hint(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (_isVideoMode) return l10n.videoComposerHintNoContext;
    return l10n.chatInputBarHint;
  }

  void _handleSend() {
    if (_isVideoMode) {
      if (widget.loading) return;
      _submitComposer(widget.onSend);
      return;
    }
    // Queue-first (§3.2): during a run the primary Enter action queues the
    // input instead of dropping it; the idle path is unchanged. Without a
    // queue handler the bar must never swallow the input.
    if (widget.loading && widget.onQueue != null) {
      _handleQueueSubmit();
      return;
    }
    _submitComposer(widget.onSend);
  }

  /// Queue: enqueue the full input (text + attachments) for the running turn.
  void _handleQueueSubmit() {
    _submitComposer(widget.onQueue);
  }

  /// Send now: inject pure text into the running turn. When the gate fails
  /// (attachments / slash command / AI Team) the input falls back to the
  /// queue so nothing is silently dropped (§3.2).
  void _handleSendNow() {
    // Idle Ctrl/Cmd+Enter is a normal send (§3.3).
    if (!widget.loading) {
      _handleSend();
      return;
    }
    final reason = sendNowBlockReason(
      loading: widget.loading,
      text: _controller.text,
      imageCount: _images.length,
      documentCount: _docs.length,
      teamActive: widget.sendNowTeamBlocked,
    );
    if (reason != SendNowBlockReason.none || widget.onSendNow == null) {
      _handleQueueSubmit();
      return;
    }
    widget.onSendNow?.call(_controller.text.trim());
    _clearComposer();
    setState(() {});
    _refocusAfterSend();
  }

  void _submitComposer(ValueChanged<ChatInputData>? handler) {
    final text = _controller.text.trim();
    if (text.isEmpty && _images.isEmpty && _docs.isEmpty) return;
    // Never clear the composer without a receiver: a null handler must not
    // silently discard the user's input.
    if (handler == null) return;
    ChatInputData data;
    if (_isVideoMode) {
      final l10n = AppLocalizations.of(context)!;
      if (_videoBlockReason(l10n) != null) return;
      if (text.isEmpty) return;
      final caps = widget.videoCapabilities!;
      final draft = (_currentVideoDraft() ?? const VideoComposerDraft())
          .normalize(caps);
      data = ChatInputData(
        text: text,
        imagePaths: draft.rolePaths,
        documents: const <DocumentAttachment>[],
        videoOptions: draft.toOptions(modelName: widget.videoModelId),
        videoInputs: draft.toInputs(),
      );
    } else {
      data = ChatInputData(
        text: text,
        imagePaths: List.of(_images),
        documents: List.of(_docs),
      );
    }
    handler(data);
    _clearComposer();
    setState(() {});
    _refocusAfterSend();
  }

  void _clearComposer() {
    if (_isVideoMode) {
      final current = _currentVideoDraft() ?? const VideoComposerDraft();
      _saveVideoDraft(
        current.copyWith(
          clearFirstFrame: true,
          clearLastFrame: true,
          referencePaths: const <String>[],
        ),
      );
      _videoWarning = null;
    }
    _controller.clear();
    _images.clear();
    _docs.clear();
    _lastHasText = false;
    _lastShowExpandButton = false;
    _lastSendNowBlockReason = _computeSendNowBlockReason();
    _dismissAutocomplete();
  }

  void _dismissAutocomplete() {
    _dismissedAutocompleteKey = null;
    _slashRefreshRequested = false;
    _hideAutocomplete();
  }

  VoidCallback? _wrapToolbarTap(VoidCallback? callback) {
    if (callback == null) return null;
    return () {
      _dismissAutocomplete();
      callback();
    };
  }

  // Chains onto node.onKeyEvent; assumes LIFO detach order when a FocusNode is
  // shared across widgets (restored only when our handler is still installed).
  void _attachFocusNode(FocusNode node) {
    node.addListener(_onComposerFocusChanged);
    _wrappedFocusNode = node;
    _previousFocusOnKeyEvent = node.onKeyEvent;
    node.onKeyEvent = _handleFocusKeyEvent;
  }

  void _detachFocusNode() {
    final node = _wrappedFocusNode;
    if (node == null) return;
    node.removeListener(_onComposerFocusChanged);
    if (identical(node.onKeyEvent, _handleFocusKeyEvent)) {
      node.onKeyEvent = _previousFocusOnKeyEvent;
    }
    _wrappedFocusNode = null;
    _previousFocusOnKeyEvent = null;
  }

  void _onComposerControllerChanged() => _syncAutocomplete();

  void _onComposerFocusChanged() => _syncAutocomplete();

  void _onSettingsChanged() => _syncAutocomplete();

  void _scheduleAutocompleteSync() {
    if (_autocompleteSyncScheduled || !mounted) return;
    _autocompleteSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _autocompleteSyncScheduled = false;
      if (mounted) _syncAutocomplete();
    });
  }

  void _hideAutocomplete() {
    final hadTrigger = _autocompleteTrigger != null;
    final wasShowing = _autocompleteOverlayController.isShowing;
    _autocompleteTrigger = null;
    _autocompleteIndex = 0;
    if (wasShowing) {
      _autocompleteOverlayController.hide();
    }
    if ((hadTrigger || wasShowing) && mounted) {
      setState(() {});
    }
  }

  int _filteredAutocompleteCount(
    ComposerAutocompleteTrigger trigger,
    SettingsProvider settings,
  ) {
    return switch (trigger.kind) {
      ComposerAutocompleteKind.skill => filterAutocompleteSkills(
        widget.autocompleteSkills,
        trigger.query,
      ).length,
      ComposerAutocompleteKind.subagent =>
        filterAutocompleteSubagents(
              settings.subagentProfiles,
              trigger.query,
            ).length +
            (_showConversationsEntry(trigger) ? 1 : 0),
      ComposerAutocompleteKind.conversation => filterAutocompleteConversations(
        _autocompleteConversations,
        trigger.query,
      ).length,
    };
  }

  /// Whether the `@` menu renders its Conversations entry above the profiles.
  ///
  /// Mirrors Anybuff's pivot row: it stays visible while the typed query is
  /// still a prefix of `conversations`, so typing `@` (or `@conv`) offers the
  /// conversation list without requiring the full `@conv:` token.
  bool _showConversationsEntry(ComposerAutocompleteTrigger trigger) =>
      trigger.kind == ComposerAutocompleteKind.subagent &&
      _autocompleteConversations.isNotEmpty &&
      'conversations'.startsWith(trigger.query);

  /// Conversations eligible for `@conv:` — same assistant scope as the
  /// reference tools, newest first. Read lazily (only while the trigger is
  /// active), so the composer never rebuilds on every chat notification.
  List<ConversationMentionInfo> _buildConversationMentionPool() {
    try {
      final chatService = context.read<ChatService>();
      final assistants = context.read<AssistantProvider>();
      final names = <String, String>{
        for (final a in assistants.assistants) a.id: a.name,
      };
      final currentId = chatService.currentConversationId;
      final currentConversation = currentId == null
          ? null
          : chatService.getConversation(currentId);
      // Scope exactly like the send-time fence: the conversation's own
      // assistant wins over the provider's current selection.
      return conversationMentionInfos(
        chatService.getAllConversations(),
        assistantId:
            currentConversation?.assistantId ??
            assistants.currentAssistantId ??
            '',
        excludeConversationId: currentId,
        assistantNames: names,
      );
    } catch (_) {
      return const <ConversationMentionInfo>[];
    }
  }

  void _syncAutocomplete() {
    if (!mounted) return;
    if (_isVideoMode) {
      _slashRefreshRequested = false;
      _hideAutocomplete();
      return;
    }
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      _scheduleAutocompleteSync();
      return;
    }

    final selection = _controller.selection;
    final text = _controller.text;
    if (!_effectiveFocusNode.hasFocus ||
        !selection.isValid ||
        !selection.isCollapsed) {
      _slashRefreshRequested = false;
      _hideAutocomplete();
      return;
    }
    if (_isComposingActive) {
      _hideAutocomplete();
      return;
    }

    final caret = selection.extentOffset;
    if (isSlashSkillPromptStart(text, caret)) {
      if (!_slashRefreshRequested) {
        _slashRefreshRequested = true;
        widget.onRequestRefreshSkills?.call();
      }
    } else {
      _slashRefreshRequested = false;
    }

    final settings = context.read<SettingsProvider>();
    final subagentsEnabled = settings.isWorkspaceToolEnabled(
      spawnSubagentToolName,
    );
    // Building the conversation pool walks every conversation; do it only
    // when the caret sits on a line that still holds a reference token, or on
    // the leading `@` token whose menu offers the Conversations entry. A
    // token on an earlier line cannot be the one being typed.
    final caretLineStart = caret > 0
        ? text.lastIndexOf('\n', caret - 1) + 1
        : 0;
    final caretLine = caret <= text.length
        ? text.substring(caretLineStart, caret).toLowerCase()
        : '';
    final needsConversationPool =
        caretLine.contains('@conv:') ||
        (subagentsEnabled && isAtSubagentPromptStart(text, caret));
    final conversationMentions = needsConversationPool
        ? _buildConversationMentionPool()
        : const <ConversationMentionInfo>[];
    _autocompleteConversations = conversationMentions;
    final trigger = detectComposerAutocomplete(
      text,
      caret,
      subagentsEnabled: subagentsEnabled,
      hasSkills: widget.autocompleteSkills.isNotEmpty,
      conversationMentions: conversationMentions,
    );

    if (trigger == null) {
      _dismissedAutocompleteKey = null;
      _hideAutocomplete();
      return;
    }

    if (_dismissedAutocompleteKey == trigger.dismissalKey) {
      _hideAutocomplete();
      return;
    }
    if (_dismissedAutocompleteKey != null &&
        _dismissedAutocompleteKey != trigger.dismissalKey) {
      _dismissedAutocompleteKey = null;
    }

    final itemsCount = _filteredAutocompleteCount(trigger, settings);
    final prev = _autocompleteTrigger;
    final sameQuery =
        prev != null &&
        prev.kind == trigger.kind &&
        prev.query == trigger.query;
    final nextIndex = itemsCount == 0
        ? 0
        : (sameQuery ? _autocompleteIndex.clamp(0, itemsCount - 1) : 0);

    final changed =
        _autocompleteTrigger != trigger ||
        _autocompleteIndex != nextIndex ||
        !_autocompleteOverlayController.isShowing;

    _autocompleteTrigger = trigger;
    _autocompleteIndex = nextIndex;
    if (!_autocompleteOverlayController.isShowing) {
      _autocompleteOverlayController.show();
    }
    if (changed) {
      setState(() {});
    }
  }

  KeyEventResult _handleFocusKeyEvent(FocusNode node, KeyEvent event) {
    // Never intercept hardware keys while an IME composition (e.g. Microsoft
    // Bopomofo / Pinyin) is active; let the platform IME handle every event.
    if (_isComposingActive) {
      return _previousFocusOnKeyEvent?.call(node, event) ??
          KeyEventResult.ignored;
    }

    final trigger = _autocompleteTrigger;
    if (trigger != null) {
      if (event is KeyDownEvent || event is KeyRepeatEvent) {
        final key = event.logicalKey;
        if (key == LogicalKeyboardKey.escape && event is KeyDownEvent) {
          _dismissedAutocompleteKey = trigger.dismissalKey;
          _hideAutocomplete();
          return KeyEventResult.handled;
        }

        final settings = context.read<SettingsProvider>();
        final itemsCount = _filteredAutocompleteCount(trigger, settings);
        if (itemsCount > 0) {
          if (key == LogicalKeyboardKey.arrowDown) {
            setState(() {
              _autocompleteIndex = (_autocompleteIndex + 1) % itemsCount;
            });
            return KeyEventResult.handled;
          }
          if (key == LogicalKeyboardKey.arrowUp) {
            setState(() {
              _autocompleteIndex =
                  (_autocompleteIndex - 1 + itemsCount) % itemsCount;
            });
            return KeyEventResult.handled;
          }
          final hw = HardwareKeyboard.instance;
          final hasModifier =
              hw.isShiftPressed ||
              hw.isControlPressed ||
              hw.isMetaPressed ||
              hw.isAltPressed;
          if (!hasModifier &&
              event is KeyDownEvent &&
              (key == LogicalKeyboardKey.tab ||
                  key == LogicalKeyboardKey.enter ||
                  key == LogicalKeyboardKey.numpadEnter)) {
            _acceptAutocompleteSelection();
            return KeyEventResult.handled;
          }
        }
      }
    }

    final ctx = node.context;
    final isTabletOrDesktop =
        ctx != null && MediaQuery.sizeOf(ctx).width >= AppBreakpoints.tablet;
    final key = event.logicalKey;
    final isEnter =
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter;

    // Enter handling on tablet/desktop: Enter=send, Shift+Enter=newline,
    // Ctrl/Cmd+Enter=Send now. Never swallow KeyUpEvent.
    if (isEnter && isTabletOrDesktop) {
      if (event is KeyUpEvent) return KeyEventResult.ignored;
      final hw = HardwareKeyboard.instance;
      if (hw.isAltPressed) return KeyEventResult.ignored;
      final shift = hw.isShiftPressed;
      final controlOrMeta = hw.isControlPressed || hw.isMetaPressed;
      if (event is KeyRepeatEvent) {
        if (shift && !controlOrMeta) {
          _insertNewlineAtCursor();
        }
        return KeyEventResult.handled;
      }
      if (event is KeyDownEvent) {
        if (shift && !controlOrMeta) {
          _insertNewlineAtCursor();
        } else if (controlOrMeta) {
          _handleSendNow();
        } else {
          _handleSend();
        }
        return KeyEventResult.handled;
      }
    }

    // Arrow repeat fix only needed on iOS tablets
    final isIosTablet =
        defaultTargetPlatform == TargetPlatform.iOS && isTabletOrDesktop;
    final isArrow =
        key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight;
    if (isIosTablet && isArrow) {
      final hw = HardwareKeyboard.instance;
      final shift = hw.isShiftPressed;
      final byWord = hw.isAltPressed || hw.isMetaPressed || hw.isControlPressed;

      void moveOnce() {
        if (key == LogicalKeyboardKey.arrowLeft) {
          _moveCaret(-1, extend: shift, byWord: byWord);
        } else if (key == LogicalKeyboardKey.arrowRight) {
          _moveCaret(1, extend: shift, byWord: byWord);
        }
      }

      if (event is KeyDownEvent) {
        moveOnce();
        if (!_repeatTimers.containsKey(key)) {
          Timer? periodic;
          final starter = Timer(_repeatInitialDelay, () {
            periodic = Timer.periodic(_repeatPeriod, (_) => moveOnce());
            _repeatTimers[key] = periodic!;
          });
          _repeatTimers[key] = starter;
        }
        return KeyEventResult.handled;
      } else if (event is KeyRepeatEvent) {
        return KeyEventResult.handled;
      } else if (event is KeyUpEvent) {
        final t = _repeatTimers.remove(key);
        try {
          t?.cancel();
        } catch (_) {}
        return KeyEventResult.handled;
      }
    }

    return _previousFocusOnKeyEvent?.call(node, event) ??
        KeyEventResult.ignored;
  }

  void _acceptAutocompleteSelection() {
    final trigger = _autocompleteTrigger;
    if (trigger == null) return;
    final settings = context.read<SettingsProvider>();
    switch (trigger.kind) {
      case ComposerAutocompleteKind.skill:
        final list = filterAutocompleteSkills(
          widget.autocompleteSkills,
          trigger.query,
        );
        if (list.isEmpty) return;
        _selectAutocompleteSkill(
          list[_autocompleteIndex.clamp(0, list.length - 1)],
        );
      case ComposerAutocompleteKind.subagent:
        final showEntry = _showConversationsEntry(trigger);
        if (showEntry && _autocompleteIndex == 0) {
          _openAutocompleteConversationMenu();
          return;
        }
        final list = filterAutocompleteSubagents(
          settings.subagentProfiles,
          trigger.query,
        );
        if (list.isEmpty) return;
        final rowIndex = _autocompleteIndex - (showEntry ? 1 : 0);
        _selectAutocompleteSubagent(list[rowIndex.clamp(0, list.length - 1)]);
      case ComposerAutocompleteKind.conversation:
        final list = filterAutocompleteConversations(
          _autocompleteConversations,
          trigger.query,
        );
        if (list.isEmpty) return;
        _selectAutocompleteConversation(
          list[_autocompleteIndex.clamp(0, list.length - 1)],
        );
    }
  }

  void _selectAutocompleteSkill(SkillDefinition skill) =>
      _applyAutocompleteInsertion(
        ComposerAutocompleteKind.skill,
        '/skill ${skill.name} ',
      );

  void _selectAutocompleteSubagent(SubagentProfile profile) =>
      _applyAutocompleteInsertion(
        ComposerAutocompleteKind.subagent,
        '@${profile.id} ',
      );

  /// Turns the active `@<query>` token into `@conv:` and re-syncs so the menu
  /// switches from the profile list to the conversation list. Mirrors
  /// Anybuff's "Conversations…" entry, a pivot into the reference menu rather
  /// than an insertion.
  void _openAutocompleteConversationMenu() {
    final trigger = _autocompleteTrigger;
    if (trigger == null || trigger.kind != ComposerAutocompleteKind.subagent) {
      return;
    }
    final applied = applyAutocompleteSelection(
      text: _controller.text,
      trigger: trigger,
      insertion: '@conv:',
    );
    _dismissedAutocompleteKey = null;
    _autocompleteTrigger = null;
    _autocompleteIndex = 0;
    _controller.value = TextEditingValue(
      text: applied.text,
      selection: TextSelection.collapsed(offset: applied.cursor),
      composing: TextRange.empty,
    );
    _effectiveFocusNode.requestFocus();
    _syncAutocomplete();
    _ensureCaretVisible();
  }

  void _selectAutocompleteConversation(ConversationMentionInfo conversation) =>
      _applyAutocompleteInsertion(
        ComposerAutocompleteKind.conversation,
        '${conversationMentionToken(conversation.title)} ',
      );

  void _applyAutocompleteInsertion(
    ComposerAutocompleteKind expectedKind,
    String insertion,
  ) {
    final trigger = _autocompleteTrigger;
    if (trigger == null || trigger.kind != expectedKind) return;
    final applied = applyAutocompleteSelection(
      text: _controller.text,
      trigger: trigger,
      insertion: insertion,
    );
    _dismissedAutocompleteKey = null;
    _autocompleteTrigger = null;
    _autocompleteIndex = 0;
    if (_autocompleteOverlayController.isShowing) {
      _autocompleteOverlayController.hide();
    }
    _controller.value = TextEditingValue(
      text: applied.text,
      selection: TextSelection.collapsed(offset: applied.cursor),
      composing: TextRange.empty,
    );
    _effectiveFocusNode.requestFocus();
    setState(() {});
    _ensureCaretVisible();
  }

  void _insertSubagentMention(String profileId) {
    final mention = '@$profileId';
    final text = _controller.text;
    if (text.trimLeft().toLowerCase().startsWith(mention)) {
      _effectiveFocusNode.requestFocus();
      return;
    }
    // Replace an existing leading mention instead of stacking two of them
    // (Continue → pick another profile must yield one unambiguous task).
    // A `@conv:<title>` reference is not a profile mention: the id must end at
    // whitespace, never at the reference's colon.
    final leadingMention = RegExp(
      r'^\s*@[a-zA-Z0-9][a-zA-Z0-9_-]{0,39}(?=\s|$)\s*',
    ).firstMatch(text);
    if (leadingMention != null) {
      final rest = text.substring(leadingMention.end);
      final next = '$mention ${rest.trimLeft()}';
      _controller.value = TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: next.length),
      );
      setState(() {});
      _effectiveFocusNode.requestFocus();
      return;
    }
    final value = _controller.value;
    final selection = value.selection;
    final offset = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;
    final before = text.substring(0, offset);
    final after = text.substring(end);
    final prefix =
        before.isEmpty || before.endsWith(' ') || before.endsWith('\n')
        ? ''
        : ' ';
    final inserted = '$prefix$mention ';
    final next = before + inserted + after;
    final cursor = before.length + inserted.length;
    _controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: cursor),
    );
    setState(() {});
    _effectiveFocusNode.requestFocus();
  }

  // Keep focus on desktop so user can continue typing.
  void _refocusAfterSend() {
    try {
      if (Platform.isMacOS || Platform.isWindows || Platform.isLinux) {
        _effectiveFocusNode.requestFocus();
      }
    } catch (_) {}
  }

  /// Send now button with the block-reason tooltip (disabled when the input
  /// cannot be steered — §3.2).
  Widget _buildSendNowButton(AppLocalizations l10n) {
    final reason = sendNowBlockReason(
      loading: widget.loading,
      text: _controller.text,
      imageCount: _images.length,
      documentCount: _docs.length,
      teamActive: widget.sendNowTeamBlocked,
    );
    final enabled =
        reason == SendNowBlockReason.none && widget.onSendNow != null;
    final tooltip = switch (reason) {
      SendNowBlockReason.attachments => l10n.composerSendNowAttachmentsHint,
      SendNowBlockReason.command => l10n.composerSendNowCommandHint,
      SendNowBlockReason.delegation => l10n.composerSendNowDelegationHint,
      SendNowBlockReason.conversationReference =>
        l10n.composerSendNowConversationHint,
      SendNowBlockReason.team => l10n.composerSendNowTeamHint,
      _ => l10n.composerSendNowTooltip,
    };
    return _ComposerSendNowButton(
      key: const ValueKey('composer-send-now-button'),
      tooltip: tooltip,
      enabled: enabled,
      onTap: enabled ? _handleSendNow : null,
    );
  }

  void _insertNewlineAtCursor() {
    final value = _controller.value;
    final selection = value.selection;
    final text = value.text;
    final len = text.length;
    final TextEditingValue nextValue;
    if (!selection.isValid) {
      nextValue = value.copyWith(
        text: '$text\n',
        selection: TextSelection.collapsed(offset: len + 1),
        composing: TextRange.empty,
      );
    } else {
      final start = math.min(selection.start, selection.end).clamp(0, len);
      final end = math.max(selection.start, selection.end).clamp(0, len);
      final newText = text.replaceRange(start, end, '\n');
      nextValue = value.copyWith(
        text: newText,
        selection: TextSelection.collapsed(offset: start + 1),
        composing: TextRange.empty,
      );
    }
    _applyComposerEdit(nextValue);
    _syncTextUiFlags(forceSetState: true);
    _ensureCaretVisible();
  }

  // Keep the caret visible after programmatic edits (e.g., Shift+Enter insert)
  void _ensureCaretVisible() {
    try {
      final selection = _controller.selection;
      if (!selection.isValid) return;
      final focusContext = _effectiveFocusNode.context;
      if (focusContext == null) return;
      final editable = focusContext
          .findAncestorStateOfType<EditableTextState>();
      if (editable == null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        try {
          editable.bringIntoView(selection.extent);
        } catch (_) {}
      });
    } catch (_) {}
  }

  // Instance method for contextMenuBuilder to avoid flickering caused by recreating
  // the callback on every build. See: https://github.com/flutter/flutter/issues/150551
  Widget _buildContextMenu(BuildContext context, EditableTextState state) {
    // Suppress context menu during app lifecycle transitions to avoid flickering
    if (_suppressContextMenu) {
      return const SizedBox.shrink();
    }
    if (Platform.isIOS) {
      final items = <ContextMenuButtonItem>[];
      try {
        final appL10n = AppLocalizations.of(context)!;
        final materialL10n = MaterialLocalizations.of(context);
        final value = _controller.value;
        final selection = value.selection;
        final hasSelection = selection.isValid && !selection.isCollapsed;
        final hasText = value.text.isNotEmpty;

        // Cut
        if (hasSelection) {
          items.add(
            ContextMenuButtonItem(
              onPressed: () async {
                try {
                  final start = selection.start;
                  final end = selection.end;
                  final text = value.text.substring(start, end);
                  await Clipboard.setData(ClipboardData(text: text));
                  final newText = value.text.replaceRange(start, end, '');
                  _controller.value = value.copyWith(
                    text: newText,
                    selection: TextSelection.collapsed(offset: start),
                  );
                } catch (_) {}
                state.hideToolbar();
              },
              label: materialL10n.cutButtonLabel,
            ),
          );
        }

        // Copy
        if (hasSelection) {
          items.add(
            ContextMenuButtonItem(
              onPressed: () async {
                try {
                  final start = selection.start;
                  final end = selection.end;
                  final text = value.text.substring(start, end);
                  await Clipboard.setData(ClipboardData(text: text));
                } catch (_) {}
                state.hideToolbar();
              },
              label: materialL10n.copyButtonLabel,
            ),
          );
        }

        // Paste (text or image via _handlePasteFromClipboard)
        items.add(
          ContextMenuButtonItem(
            onPressed: () {
              _handlePasteFromClipboard();
              state.hideToolbar();
            },
            label: materialL10n.pasteButtonLabel,
          ),
        );

        // Insert newline
        items.add(
          ContextMenuButtonItem(
            onPressed: () {
              _insertNewlineAtCursor();
              state.hideToolbar();
            },
            label: appL10n.chatInputBarInsertNewline,
          ),
        );

        // Select all
        if (hasText) {
          items.add(
            ContextMenuButtonItem(
              onPressed: () {
                try {
                  _controller.selection = TextSelection(
                    baseOffset: 0,
                    extentOffset: value.text.length,
                  );
                } catch (_) {}
                state.hideToolbar();
              },
              label: materialL10n.selectAllButtonLabel,
            ),
          );
        }
      } catch (_) {}
      return AdaptiveTextSelectionToolbar.buttonItems(
        anchors: state.contextMenuAnchors,
        buttonItems: items,
      );
    }

    // Other platforms: keep default behavior, but route the Paste button
    // through our handler so long pastes become file attachments.
    final items = state.contextMenuButtonItems
        .map((item) {
          if (item.type != ContextMenuButtonType.paste) return item;
          return item.copyWith(
            onPressed: () {
              unawaited(_handlePasteFromClipboard());
              state.hideToolbar();
            },
          );
        })
        .toList(growable: false);
    return AdaptiveTextSelectionToolbar.buttonItems(
      anchors: state.contextMenuAnchors,
      buttonItems: items,
    );
  }

  Future<void> _handlePasteFromClipboard() async {
    if (_isPasting || _isComposingActive) return;
    _isPasting = true;
    try {
      await _performClipboardPaste();
    } finally {
      _isPasting = false;
    }
  }

  Future<void> _performClipboardPaste() async {
    // 1) Prefer reading via super_clipboard for better Windows support
    try {
      final clipboard = SystemClipboard.instance;
      if (clipboard != null) {
        final reader = await clipboard.read();

        // Helper: read bytes for a given file format from DataReader (ClipboardReader or item)
        Future<Uint8List?> _readFileBytes(
          DataReader dataReader,
          FileFormat format,
        ) async {
          try {
            final completer = Completer<Uint8List?>();
            final progress = dataReader.getFile(
              format,
              (file) async {
                try {
                  final bytes = await file.readAll();
                  if (!completer.isCompleted) completer.complete(bytes);
                } catch (e) {
                  if (!completer.isCompleted) completer.completeError(e);
                }
              },
              onError: (e) {
                if (!completer.isCompleted) completer.completeError(e);
              },
            );
            if (progress == null) {
              if (!completer.isCompleted) completer.complete(null);
            }
            return await completer.future;
          } catch (_) {
            return null;
          }
        }

        // Helper: persist bytes as a file under upload directory
        Future<String?> _saveImageBytes(String format, Uint8List bytes) async {
          try {
            final dir = await AppDirectories.getUploadDirectory();
            if (!await dir.exists()) {
              await dir.create(recursive: true);
            }
            final ts = DateTime.now().millisecondsSinceEpoch;
            final ext = format.toLowerCase();
            String name = 'paste_${ts}.${ext == 'jpeg' ? 'jpg' : ext}';
            String destPath = p.join(dir.path, name);
            if (await File(destPath).exists()) {
              name =
                  'paste_${ts}_${DateTime.now().microsecondsSinceEpoch}.${ext == 'jpeg' ? 'jpg' : ext}';
              destPath = p.join(dir.path, name);
            }
            await File(destPath).writeAsBytes(bytes, flush: true);
            return destPath;
          } catch (_) {
            return null;
          }
        }

        // Try aggregated formats in priority: png > jpeg > gif > webp
        Uint8List? bytes;
        String? fmt;
        if (reader.canProvide(Formats.png)) {
          bytes = await _readFileBytes(reader, Formats.png);
          fmt = 'png';
        }
        bytes ??= reader.canProvide(Formats.jpeg)
            ? await _readFileBytes(reader, Formats.jpeg)
            : null;
        fmt = (bytes != null && fmt == null) ? 'jpeg' : fmt;
        if (bytes == null && reader.canProvide(Formats.gif)) {
          bytes = await _readFileBytes(reader, Formats.gif);
          fmt = 'gif';
        }
        if (bytes == null && reader.canProvide(Formats.webp)) {
          bytes = await _readFileBytes(reader, Formats.webp);
          fmt = 'webp';
        }

        if (bytes == null) {
          // Try per-item formats
          for (final item in reader.items) {
            if (bytes == null && item.canProvide(Formats.png)) {
              bytes = await _readFileBytes(item, Formats.png);
              fmt = 'png';
            }
            if (bytes == null && item.canProvide(Formats.jpeg)) {
              bytes = await _readFileBytes(item, Formats.jpeg);
              fmt = 'jpeg';
            }
            if (bytes == null && item.canProvide(Formats.gif)) {
              bytes = await _readFileBytes(item, Formats.gif);
              fmt = 'gif';
            }
            if (bytes == null && item.canProvide(Formats.webp)) {
              bytes = await _readFileBytes(item, Formats.webp);
              fmt = 'webp';
            }
            if (bytes != null) break;
          }
        }

        if (bytes != null && bytes.isNotEmpty && fmt != null) {
          final savedPath = await _saveImageBytes(fmt, bytes);
          if (savedPath != null) {
            _addImages([savedPath]);
            return;
          }
        }

        // If clipboard has plain text via super_clipboard, paste it
        if (reader.canProvide(Formats.plainText)) {
          try {
            final String? text = await reader.readValue(Formats.plainText);
            if (text != null && text.isNotEmpty) {
              await _handlePastedText(text);
              return;
            }
          } catch (_) {}
        }
      }
    } catch (_) {}

    // 2) Fallback: legacy platform channel image handling
    final imageTempPaths = await ClipboardImages.getImagePaths();
    if (imageTempPaths.isNotEmpty) {
      final persisted = await _persistClipboardImages(imageTempPaths);
      if (persisted.isNotEmpty) {
        _addImages(persisted);
      }
      return;
    }

    // 3) Try files via platform channel on desktop (Finder/Explorer copies)
    bool handledFiles = false;
    try {
      if (Platform.isMacOS || Platform.isWindows || Platform.isLinux) {
        final filePaths = await ClipboardImages.getFilePaths();
        if (filePaths.isNotEmpty) {
          final saved = await _copyFilesToUpload(filePaths);
          if (saved.images.isNotEmpty) _addImages(saved.images);
          if (saved.docs.isNotEmpty) _addFiles(saved.docs);
          handledFiles = saved.images.isNotEmpty || saved.docs.isNotEmpty;
        }
      }
    } catch (_) {}
    if (handledFiles) return;

    // 4) Last resort: paste text via Flutter Clipboard API
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text ?? '';
      if (text.isEmpty) return;
      await _handlePastedText(text);
    } catch (_) {}
  }

  /// Pastes [text] into the composer, or saves it as a `.txt` attachment when
  /// it exceeds the user-configured threshold and “long paste as file” is on.
  Future<void> _handlePastedText(String text) async {
    if (!mounted) return;
    if (_isVideoMode) {
      _insertPastedText(text);
      return;
    }
    final settings = context.read<SettingsProvider>();
    final threshold = settings.longPasteAsFileThreshold;
    final isLongPaste =
        settings.longPasteAsFile &&
        text.characters.take(threshold + 1).length > threshold;
    if (!isLongPaste) {
      _insertPastedText(text);
      return;
    }

    File? file;
    try {
      final dir = await AppDirectories.getUploadDirectory();
      await dir.create(recursive: true);
      file = await _reservePastedTextFile(dir);
      await file.writeAsString(text, flush: true);
      if (!mounted) {
        await _deleteUnclaimedPastedText(file);
        return;
      }
      _addFiles([
        DocumentAttachment(
          path: file.path,
          fileName: p.basename(file.path),
          mime: 'text/plain',
        ),
      ]);
    } catch (_) {
      await _deleteUnclaimedPastedText(file);
    }
  }

  void _insertPastedText(String text) {
    if (!mounted || _isComposingActive) return;
    final value = _controller.value;
    final selection = value.selection;
    final len = value.text.length;
    final TextEditingValue nextValue;
    if (!selection.isValid) {
      nextValue = value.copyWith(
        text: value.text + text,
        selection: TextSelection.collapsed(offset: len + text.length),
        composing: TextRange.empty,
      );
    } else {
      final start = math.min(selection.start, selection.end).clamp(0, len);
      final end = math.max(selection.start, selection.end).clamp(0, len);
      final newText = value.text.replaceRange(start, end, text);
      nextValue = value.copyWith(
        text: newText,
        selection: TextSelection.collapsed(offset: start + text.length),
        composing: TextRange.empty,
      );
    }
    _applyComposerEdit(nextValue);
    _syncTextUiFlags(forceSetState: true);
  }

  Future<File> _reservePastedTextFile(Directory dir) async {
    final baseName = 'pasted_${DateTime.now().millisecondsSinceEpoch}';
    var counter = 0;
    while (true) {
      final suffix = counter == 0 ? '' : '($counter)';
      final file = File(p.join(dir.path, '$baseName$suffix.txt'));
      try {
        return await file.create(exclusive: true);
      } on FileSystemException {
        if (!await file.exists()) rethrow;
        counter++;
      }
    }
  }

  Future<void> _deleteUnclaimedPastedText(File? file) async {
    if (file == null) return;
    try {
      if (await file.exists()) await file.delete();
    } catch (error) {
      debugPrint(
        '[ChatInputBar] Failed to delete unclaimed pasted text ${file.path}: $error',
      );
    }
  }

  // Copy arbitrary files to upload directory (without deleting the source),
  // split into images and document attachments.
  Future<({List<String> images, List<DocumentAttachment> docs})>
  _copyFilesToUpload(List<String> srcPaths) async {
    final images = <String>[];
    final docs = <DocumentAttachment>[];
    try {
      final dir = await AppDirectories.getUploadDirectory();
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      for (final raw in srcPaths) {
        try {
          final src = raw.startsWith('file://') ? raw.substring(7) : raw;
          final from = File(src);
          if (!await from.exists()) continue;
          final baseName = p.basename(src);
          String destPath = p.join(dir.path, baseName);
          // Avoid overwriting existing files
          if (await File(destPath).exists()) {
            final name = p.basenameWithoutExtension(baseName);
            final ext = p.extension(baseName);
            destPath = p.join(
              dir.path,
              '${name}_${DateTime.now().millisecondsSinceEpoch}$ext',
            );
          }
          await File(destPath).writeAsBytes(await from.readAsBytes());
          if (_isImageExtension(baseName)) {
            images.add(destPath);
          } else {
            final mime = _inferMimeByExtension(baseName);
            docs.add(
              DocumentAttachment(
                path: destPath,
                fileName: baseName,
                mime: mime,
              ),
            );
          }
        } catch (_) {}
      }
    } catch (_) {}
    return (images: images, docs: docs);
  }

  /// Anchored context menu used by the desktop/tablet row and as the mobile
  /// fallback when no dedicated sheet callback is supplied.
  void _showContextManagementMenu(
    BuildContext context, {
    GlobalKey? anchorKey,
  }) {
    // The header binds to the notifier, so a fire-and-forget refresh is enough
    // to replace a stale `...` denominator once the menu is open.
    widget.onRefreshContextUsage?.call();
    final l10n = AppLocalizations.of(context)!;
    final usage = widget.contextUsage?.value;
    // A snapshot alone is enough for the header: when the window is unknown
    // it still shows `used / ...` without a percentage.
    final hasUsage = usage != null;
    final isolated = widget.contextIsolated;
    final showCompressionSuggestion =
        hasUsage && widget.hasActiveContextCheckpoint && usage.rawRatio >= 0.75;
    showDesktopAnchoredMenu(
      context,
      anchorKey: anchorKey ?? _contextMgmtAnchorKey,
      header: hasUsage
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ContextUsageMenuHeader(
                  listenable: widget.contextUsage!,
                  showDivider: false,
                  runningListenable: _contextUsageRunning,
                  conversationCost: widget.conversationCost,
                ),
                if (showCompressionSuggestion)
                  ValueListenableBuilder<ContextUsageSnapshot?>(
                    valueListenable: widget.contextUsage!,
                    builder: (context, snapshot, _) {
                      if (snapshot == null || snapshot.rawRatio < 0.75) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                        child: Row(
                          children: [
                            Icon(
                              Lucide.TriangleAlert,
                              size: 13,
                              color: Theme.of(context).colorScheme.tertiary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                l10n.contextManagementSuggestCompress,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: Theme.of(context).colorScheme.tertiary,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                Divider(
                  height: 1,
                  thickness: 1,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Theme.of(context).colorScheme.outlineVariant
                            .withValues(alpha: 0.2),
                ),
              ],
            )
          : null,
      // 84 = title + bar + numbers row + padding + divider; the suggestion
      // adds ~40 for two lines at 100% text scale. Placement estimate only —
      // the menu content scrolls if the real header is taller.
      headerHeight: hasUsage
          ? (showCompressionSuggestion ? 124 : 84) +
                (widget.conversationCost?.value != null ? 30 : 0)
          : 0,
      // Wide enough for the bar, `used / max` and the percentage pill
      // without ellipsizing the denominator.
      minMenuWidth: hasUsage ? 280 : null,
      items: [
        if (widget.hasContextCheckpoints &&
            widget.onOpenContextCheckpoints != null)
          DesktopContextMenuItem(
            icon: Lucide.ListTree,
            label: l10n.contextManagementCheckpointsTitle,
            onTap: () {
              Haptics.light();
              widget.onOpenContextCheckpoints?.call();
            },
          ),
        if (widget.onCompressContext != null)
          DesktopContextMenuItem(
            icon: Lucide.package2,
            label: l10n.compressContext,
            onTap: () {
              Haptics.light();
              widget.onCompressContext?.call();
            },
          ),
        DesktopContextMenuItem(
          icon: isolated ? Lucide.RotateCcw : Lucide.SeparatorHorizontal,
          label: isolated
              ? l10n.bottomToolsSheetRestoreContext
              : l10n.bottomToolsSheetIsolateContext,
          onTap: () {
            Haptics.light();
            widget.onClearContext?.call();
          },
        ),
      ],
    );
  }

  /// Tap handler for the context action: the narrow (mobile) layout prefers
  /// the context-management sheet, everything else keeps the anchored menu.
  void _handleContextActionTap(BuildContext context) {
    if (widget.showMoreButton) {
      // A desktop window can be narrower than the tablet breakpoint. Keep the
      // desktop anchored menu there too; the mobile bottom sheet must stay
      // mobile-only even when the window is resized.
      if (_isDesktopPlatform(context)) {
        _showContextManagementMenu(
          context,
          anchorKey: _contextMgmtAnchorKey.currentContext == null
              ? _leftOverflowAnchorKey
              : _contextMgmtAnchorKey,
        );
        return;
      }
      final open = widget.onOpenContextManagement;
      if (open != null) {
        Haptics.light();
        open();
        return;
      }
      _showContextManagementMenu(context);
      return;
    }
    // Wide layout: when the action overflowed into the `+` menu its own
    // anchor container is not built, and an anchored popover would silently
    // do nothing. Anchor to the `+` button that was just tapped instead.
    _showContextManagementMenu(
      context,
      anchorKey: _contextMgmtAnchorKey.currentContext == null
          ? _leftOverflowAnchorKey
          : _contextMgmtAnchorKey,
    );
  }

  bool _isDesktopPlatform(BuildContext context) {
    final platform = Theme.of(context).platform;
    return platform == TargetPlatform.windows ||
        platform == TargetPlatform.macOS ||
        platform == TargetPlatform.linux;
  }

  String _formatVideoMb(int bytes) =>
      (bytes / (1024 * 1024)).toStringAsFixed(1);

  int _videoSourceBytes(List<String> paths) {
    var total = 0;
    for (final path in paths) {
      try {
        final f = File(path);
        if (f.existsSync()) total += f.lengthSync();
      } catch (_) {}
    }
    return total;
  }

  String? _videoBlockReason(AppLocalizations l10n) {
    final caps = widget.videoCapabilities;
    if (caps == null) return null;
    if (widget.loading) return l10n.videoSendBlockedTextStreaming;
    if (_docs.isNotEmpty) return l10n.videoDocumentNotSupported;
    final draft = (_currentVideoDraft() ?? const VideoComposerDraft())
        .normalize(caps);
    if (caps.requiresFirstFrame &&
        (draft.mode != VideoInputMode.frames ||
            (draft.firstFramePath ?? '').isEmpty)) {
      return l10n.videoFirstFrameRequired;
    }
    final text = _controller.text.trim();
    if (text.length > caps.maxPromptChars) {
      return l10n.videoOptionNotSupported;
    }
    final paths = draft.rolePaths;
    var total = 0;
    for (final path in paths) {
      if (path.startsWith('http://') || path.startsWith('https://')) {
        return l10n.videoImageNotSupported;
      }
      try {
        final f = File(path);
        if (!f.existsSync()) return l10n.videoImageNotSupported;
        final size = f.lengthSync();
        if (size > kVideoSourceMaxSingleBytes) {
          return l10n.videoSourceTooLarge;
        }
        total += size;
        if (total > kVideoSourceMaxTotalBytes) {
          return l10n.videoSourceTooLarge;
        }
      } catch (_) {
        return l10n.videoImageNotSupported;
      }
    }
    return null;
  }

  void _showVideoImageSourceSheet() {
    final l10n = AppLocalizations.of(context)!;
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                l10n.videoImageSourceTitle,
                style: Theme.of(sheetContext).textTheme.titleSmall,
              ),
            ),
            if (widget.onPickCamera != null)
              ListTile(
                leading: const Icon(Lucide.Camera),
                title: Text(l10n.bottomToolsSheetCamera),
                onTap: () {
                  Navigator.pop(sheetContext);
                  widget.onPickCamera?.call();
                },
              ),
            if (widget.onPickPhotos != null)
              ListTile(
                leading: const Icon(Lucide.Image),
                title: Text(l10n.bottomToolsSheetPhotos),
                onTap: () {
                  Navigator.pop(sheetContext);
                  widget.onPickPhotos?.call();
                },
              ),
            if (widget.onSketch != null)
              ListTile(
                leading: const Icon(Lucide.PenTool),
                title: Text(l10n.sketchTooltip),
                onTap: () {
                  Navigator.pop(sheetContext);
                  widget.onSketch?.call();
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<T?> _pickVideoOption<T>({
    required String title,
    required List<MapEntry<String, T>> options,
    required T current,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                title,
                style: Theme.of(sheetContext).textTheme.titleSmall,
              ),
            ),
            for (final opt in options)
              ListTile(
                title: Text(opt.key),
                trailing: opt.value == current
                    ? const Icon(Lucide.Check, size: 18)
                    : null,
                onTap: () => Navigator.pop(sheetContext, opt.value),
              ),
          ],
        ),
      ),
    );
  }

  Widget _videoPill({
    required String label,
    VoidCallback? onTap,
    IconData? icon,
    bool active = false,
    ThemeData? theme,
  }) {
    final t = theme ?? Theme.of(context);
    final isDark = t.brightness == Brightness.dark;
    final bg = active
        ? t.colorScheme.primary.withOpacity(0.14)
        : (isDark
              ? Colors.white.withOpacity(0.06)
              : Colors.black.withOpacity(0.04));
    final fg = onTap == null
        ? t.colorScheme.onSurface.withOpacity(0.45)
        : (active
              ? t.colorScheme.primary
              : t.colorScheme.onSurface.withOpacity(0.78));
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 13, color: fg),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _setVideoDraft(VideoComposerDraft next) {
    final caps = widget.videoCapabilities;
    if (caps == null) return;
    _saveVideoDraft(next);
    setState(() {
      _syncVideoAttachmentsFromDraft(_videoDraft!.normalize(caps));
      _videoWarning = null;
    });
  }

  Widget _buildVideoParamRow(
    BuildContext context,
    AppLocalizations l10n,
    ThemeData theme,
    VideoModelCapabilities caps,
    VideoComposerDraft draft,
  ) {
    final d = draft.normalize(caps);
    final chips = <Widget>[];
    final ratioLocked =
        caps.framesUseAutomaticRatio &&
        d.mode == VideoInputMode.frames &&
        (d.firstFramePath ?? '').isNotEmpty;
    final ratioLabel =
        (d.aspectRatio == null ||
            d.aspectRatio == 'auto' ||
            d.aspectRatio == 'adaptive')
        ? (ratioLocked
              ? l10n.videoOptionAutoFromFirstFrame
              : l10n.videoOptionAuto)
        : d.aspectRatio!;
    chips.add(
      _videoPill(
        label: ratioLabel,
        icon: ratioLocked ? Lucide.Repeat : Lucide.Crop,
        theme: theme,
        onTap: ratioLocked
            ? null
            : () async {
                final picked = await _pickVideoOption<String>(
                  title: l10n.videoOptionAspectRatio,
                  current: d.aspectRatio ?? 'auto',
                  options: [
                    for (final r in caps.aspectRatios)
                      MapEntry(r == 'auto' ? l10n.videoOptionAuto : r, r),
                  ],
                );
                if (picked == null) return;
                _setVideoDraft(
                  d.copyWith(aspectRatio: picked, lastExplicitRatio: picked),
                );
              },
      ),
    );
    final durationLabel = d.durationSec == null
        ? l10n.videoOptionAuto
        : l10n.videoDurationSeconds(d.durationSec!);
    chips.add(
      _videoPill(
        label: durationLabel,
        icon: Lucide.Timer,
        theme: theme,
        onTap: () async {
          final picked = await _pickVideoOption<int>(
            title: l10n.videoOptionDuration,
            current: d.durationSec ?? caps.durations.first,
            options: [
              for (final s in caps.durations)
                MapEntry(l10n.videoDurationSeconds(s), s),
            ],
          );
          if (picked == null) return;
          _setVideoDraft(d.copyWith(durationSec: picked));
        },
      ),
    );
    if (caps.resolutions.isNotEmpty) {
      final resLabel = d.resolution ?? caps.resolutions.first;
      chips.add(
        _videoPill(
          label: resLabel,
          icon: Lucide.Monitor,
          theme: theme,
          onTap: () async {
            final picked = await _pickVideoOption<String>(
              title: l10n.videoOptionResolution,
              current: resLabel,
              options: [for (final r in caps.resolutions) MapEntry(r, r)],
            );
            if (picked == null) return;
            _setVideoDraft(d.copyWith(resolution: picked));
          },
        ),
      );
    }
    if (caps.supportsAnyImage) {
      final modes = <VideoInputMode>[
        if (caps.supportsTextToVideo) VideoInputMode.textToVideo,
        if (caps.supportsFrames) VideoInputMode.frames,
        if (caps.maxReferenceImages > 0) VideoInputMode.references,
      ];
      if (modes.isNotEmpty) {
        final modeLabel = switch (d.mode) {
          VideoInputMode.textToVideo => l10n.videoInputModeText,
          VideoInputMode.frames => l10n.videoInputModeFrames,
          VideoInputMode.references => l10n.videoInputModeReferences,
        };
        chips.add(
          _videoPill(
            label: modeLabel,
            icon: Lucide.Video,
            active: true,
            theme: theme,
            onTap: modes.length <= 1
                ? null
                : () async {
                    final picked = await _pickVideoOption<VideoInputMode>(
                      title: l10n.videoInputModeTitle,
                      current: d.mode,
                      options: [
                        for (final m in modes)
                          MapEntry(switch (m) {
                            VideoInputMode.textToVideo =>
                              l10n.videoInputModeText,
                            VideoInputMode.frames => l10n.videoInputModeFrames,
                            VideoInputMode.references =>
                              l10n.videoInputModeReferences,
                          }, m),
                      ],
                    );
                    if (picked == null || picked == d.mode) return;
                    var next = d.copyWith(mode: picked);
                    if (picked == VideoInputMode.textToVideo) {
                      next = next.copyWith(
                        clearFirstFrame: true,
                        clearLastFrame: true,
                        referencePaths: const <String>[],
                      );
                    } else if (picked == VideoInputMode.frames) {
                      next = next.copyWith(referencePaths: const <String>[]);
                    } else {
                      next = next.copyWith(
                        clearFirstFrame: true,
                        clearLastFrame: true,
                      );
                    }
                    _setVideoDraft(next);
                  },
          ),
        );
        if (d.mode == VideoInputMode.frames) {
          chips.add(
            _videoPill(
              label:
                  '${l10n.videoFirstFrame}${(d.firstFramePath ?? '').isNotEmpty ? ' ✓' : (caps.requiresFirstFrame ? ' *' : '')}',
              icon: Lucide.Image,
              active: (d.firstFramePath ?? '').isNotEmpty,
              theme: theme,
              onTap: _showVideoImageSourceSheet,
            ),
          );
          if (caps.supportsLastFrame) {
            chips.add(
              _videoPill(
                label:
                    '${l10n.videoLastFrame}${(d.lastFramePath ?? '').isNotEmpty ? ' ✓' : ''}',
                icon: Lucide.Image,
                active: (d.lastFramePath ?? '').isNotEmpty,
                theme: theme,
                onTap: _showVideoImageSourceSheet,
              ),
            );
          }
          if ((d.firstFramePath ?? '').isNotEmpty &&
              (d.lastFramePath ?? '').isNotEmpty) {
            chips.add(
              _videoPill(
                label: l10n.videoSwapFrames,
                icon: Lucide.Repeat,
                theme: theme,
                onTap: () => _setVideoDraft(
                  d.copyWith(
                    firstFramePath: d.lastFramePath,
                    lastFramePath: d.firstFramePath,
                  ),
                ),
              ),
            );
          }
        } else if (d.mode == VideoInputMode.references) {
          chips.add(
            _videoPill(
              label: l10n.videoReferenceCount(
                d.referencePaths.length,
                caps.maxReferenceImages,
              ),
              icon: Lucide.Layers,
              active: d.referencePaths.isNotEmpty,
              theme: theme,
              onTap: d.referencePaths.length >= caps.maxReferenceImages
                  ? null
                  : _showVideoImageSourceSheet,
            ),
          );
        }
        if (d.rolePaths.isNotEmpty) {
          final used = _videoSourceBytes(d.rolePaths);
          chips.add(
            _videoPill(
              label: l10n.videoBudgetUsage(
                _formatVideoMb(used),
                _formatVideoMb(kVideoSourceMaxTotalBytes),
              ),
              icon: Lucide.HardDrive,
              theme: theme,
            ),
          );
        }
      }
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Row(
        children: [
          for (var i = 0; i < chips.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            chips[i],
          ],
        ],
      ),
    );
  }

  Widget _buildVideoBottomRow(
    BuildContext context,
    bool hasText,
    ThemeData theme,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final caps = widget.videoCapabilities!;
    final block = _videoBlockReason(l10n);
    final canSend = hasText && _docs.isEmpty && block == null;
    return Row(
      children: [
        _CompactIconButton(
          tooltip: l10n.chatInputBarSelectModelTooltip,
          icon: Lucide.Boxes,
          child: widget.modelIcon,
          modelIcon: true,
          onTap: widget.onSelectModel,
          onLongPress: widget.onLongPressSelectModel,
        ),
        if (caps.supportsAnyImage) ...[
          const SizedBox(width: 4),
          _CompactIconButton(
            tooltip: l10n.videoImageSourceTitle,
            icon: Lucide.Image,
            onTap: _showVideoImageSourceSheet,
          ),
        ],
        if (block != null)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 8, right: 4),
              child: Text(
                block,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  color: widget.loading
                      ? theme.colorScheme.onSurface.withOpacity(0.6)
                      : theme.colorScheme.error,
                ),
              ),
            ),
          )
        else
          const Spacer(),
        const SizedBox(width: 4),
        _CompactSendButton(
          enabled: canSend && !widget.loading,
          loading: widget.loading,
          onSend: _handleSend,
          onStop: widget.loading ? widget.onStop : null,
          color: theme.colorScheme.primary,
          icon: Lucide.ArrowUp,
          loadingColor: _composerStopColor(theme),
          loadingForeground: Colors.white,
        ),
      ],
    );
  }

  Widget _buildResponsiveBottomRow(
    BuildContext context,
    bool hasText,
    bool hasImages,
    bool hasDocs,
    ThemeData theme,
  ) {
    if (_isVideoMode) {
      return _buildVideoBottomRow(context, hasText, theme);
    }
    final l10n = AppLocalizations.of(context)!;
    const double spacing = 8;
    const double normalButtonW = 32; // 24 + padding(4*2)
    const double modelButtonW = 38; // 36 + padding(1*2)
    const double plusButtonW = 32;

    final settingsForOrder = context.watch<SettingsProvider>();
    final hiddenIds = settingsForOrder.chatInputButtonHidden.toSet();
    final effectiveOrder = chatInputButtonEffectiveOrder(
      settingsForOrder.chatInputButtonOrder,
    );
    final contextActionEnabled =
        widget.onClearContext != null &&
        (!widget.showMoreButton || widget.contextUsage != null);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Turn queue (§3.2/§3.3): Queue shows while a run is active and the
        // composer holds queueable input; Send now additionally requires text
        // (attachments-only shows Queue alone).
        final showQueueButton =
            widget.loading && (hasText || hasImages || hasDocs);
        final showSendNowButton = widget.loading && hasText;
        final queueButtonCount =
            (showQueueButton ? 1 : 0) + (showSendNowButton ? 1 : 0);

        // Calculate right side width to determine available left space
        double rightSideWidth = 0;
        if (widget.isDictating) {
          // stop + pause + send（3 顆按鈕）
          rightSideWidth = normalButtonW * 3 + spacing * 2;
        } else {
          if (widget.showMoreButton) {
            rightSideWidth += normalButtonW + spacing; // plus + spacing
          }
          rightSideWidth += normalButtonW; // send
          // Each queue button adds a leading spacing + its own width; the
          // left catalog budget shrinks accordingly so it overflows into the
          // existing "+" menu (no new mechanism, §3.3).
          rightSideWidth += queueButtonCount * (normalButtonW + spacing);
          // The cluster's own leading gap replaces the `+`'s trailing gap on
          // mobile; without a `+` the new gap before stop is extra.
          if (!widget.showMoreButton && queueButtonCount > 0) {
            rightSideWidth += spacing;
          }
        }

        final maxLeftW = constraints.maxWidth - rightSideWidth;
        final List<_OverflowAction> actions = [];

        if (!widget.isDictating) {
          // Model select (always present; can be hidden if overflow)
          actions.add(
            _OverflowAction(
              id: 'model',
              width: (widget.modelIcon != null) ? modelButtonW : normalButtonW,
              builder: () => _CompactIconButton(
                tooltip: l10n.chatInputBarSelectModelTooltip,
                icon: Lucide.Boxes,
                child: widget.modelIcon,
                modelIcon: true,
                onTap: widget.onSelectModel,
                onLongPress: widget.onLongPressSelectModel,
              ),
              menu: DesktopContextMenuItem(
                icon: Lucide.Boxes,
                label: l10n.chatInputBarSelectModelTooltip,
                onTap: widget.onSelectModel,
              ),
            ),
          );

          // Search button (stateful icon depending on provider config)
          final settings = settingsForOrder;
          final ap = context.watch<AssistantProvider>();
          final a = ap.currentAssistant;
          final currentProviderKey =
              a?.chatModelProvider ?? settings.currentModelProvider;
          final currentModelId = a?.chatModelId ?? settings.currentModelId;
          final cfg = (currentProviderKey != null)
              ? settings.getProviderConfig(currentProviderKey)
              : null;

          // Image ratio button for image-output models (output modality
          // includes image). Judgment is independent of the "Use Images API"
          // toggle: even with the toggle off the model may still emit images
          // via chat completions, so the ratio stays applicable.
          final imageRatio = settings.imageAspectRatio;
          if (cfg != null &&
              currentModelId != null &&
              ChatApiService.isOpenAIImageOutputModel(cfg, currentModelId)) {
            actions.add(
              _OverflowAction(
                id: 'imageRatio',
                width: normalButtonW,
                builder: () => _CompactIconButton(
                  key: _imageRatioAnchorKey,
                  tooltip:
                      '${l10n.chatInputBarImageRatioTooltip}: '
                      '${_imageRatioDisplayLabel(l10n, imageRatio)}',
                  icon: Lucide.Ratio,
                  active: imageRatio != '1:1',
                  onTap: () => _showImageRatioPicker(
                    context,
                    current: imageRatio,
                    onSelected: (r) {
                      final s = context.read<SettingsProvider>();
                      unawaited(s.setImageAspectRatio(r));
                    },
                  ),
                ),
                menu: DesktopContextMenuItem(
                  icon: Lucide.Ratio,
                  label: l10n.chatInputBarImageRatioTooltip,
                  onTap: () => _showImageRatioPicker(
                    context,
                    current: imageRatio,
                    onSelected: (r) {
                      final s = context.read<SettingsProvider>();
                      unawaited(s.setImageAspectRatio(r));
                    },
                  ),
                ),
              ),
            );
          }

          // Check built-in tools state using helper
          final toolsState = BuiltInToolsHelper.getActiveTools(
            cfg: cfg,
            modelId: currentModelId,
          );
          final builtinSearchActive = toolsState.searchActive;
          final codeExecutionActive = toolsState.codeExecutionActive;
          final appSearchEnabled = settings.searchEnabled;
          // Primary provider = the first selected service in list order
          // (multi-provider dispatch; no count badge on the button).
          final searchSelectedIds = settings.searchSelectedProviders;
          final brandAsset = (() {
            if (!appSearchEnabled || builtinSearchActive) return null;
            final services = settings.searchServices;
            final selectedSet = searchSelectedIds.toSet();
            SearchServiceOptions? options;
            for (final s in services) {
              if (selectedSet.contains(s.id)) {
                options = s;
                break;
              }
            }
            options ??= services.isNotEmpty
                ? services[settings.searchServiceSelected.clamp(
                    0,
                    services.length - 1,
                  )]
                : SearchServiceOptions.defaultOption;
            final svc = SearchService.getService(options);
            return BrandAssets.assetForName(svc.name);
          })();

          // Search button (hidden when code_execution is active)
          if (!codeExecutionActive) {
            actions.add(
              _OverflowAction(
                id: 'search',
                width: normalButtonW,
                builder: () {
                  final openSearchTap = _wrapToolbarTap(widget.onOpenSearch);
                  // Not enabled at all -> default globe
                  if (!appSearchEnabled && !builtinSearchActive) {
                    return _CompactIconButton(
                      tooltip: l10n.chatInputBarOnlineSearchTooltip,
                      icon: Lucide.Globe,
                      active: false,
                      onTap: openSearchTap,
                    );
                  }
                  // Built-in search -> magnifier icon in theme color
                  if (builtinSearchActive) {
                    return _CompactIconButton(
                      tooltip: l10n.chatInputBarOnlineSearchTooltip,
                      icon: Lucide.Search,
                      active: true,
                      onTap: openSearchTap,
                    );
                  }
                  // External provider search -> brand icon
                  return _CompactIconButton(
                    tooltip: l10n.chatInputBarOnlineSearchTooltip,
                    icon: Lucide.Globe,
                    active: true,
                    onTap: openSearchTap,
                    childBuilder: (c) {
                      final asset = brandAsset;
                      if (asset != null) {
                        if (asset.endsWith('.svg')) {
                          return SvgPicture.asset(asset, width: 24, height: 24);
                        } else {
                          return Image.asset(asset, width: 24, height: 24);
                        }
                      } else {
                        return Icon(Lucide.Globe, size: 24, color: c);
                      }
                    },
                  );
                },
                menu: () {
                  final openSearchTap = _wrapToolbarTap(widget.onOpenSearch);
                  // Prefer vector icon if brandAsset is svg, otherwise pick reasonable default
                  if (!appSearchEnabled && !builtinSearchActive) {
                    return DesktopContextMenuItem(
                      icon: Lucide.Globe,
                      label: l10n.chatInputBarOnlineSearchTooltip,
                      onTap: openSearchTap,
                    );
                  }
                  if (builtinSearchActive) {
                    return DesktopContextMenuItem(
                      icon: Lucide.Search,
                      label: l10n.chatInputBarOnlineSearchTooltip,
                      onTap: openSearchTap,
                    );
                  }
                  if (brandAsset != null && brandAsset.endsWith('.svg')) {
                    return DesktopContextMenuItem(
                      svgAsset: brandAsset,
                      label: l10n.chatInputBarOnlineSearchTooltip,
                      onTap: openSearchTap,
                    );
                  }
                  return DesktopContextMenuItem(
                    icon: Lucide.Globe,
                    label: l10n.chatInputBarOnlineSearchTooltip,
                    onTap: openSearchTap,
                  );
                }(),
              ),
            );
          }

          // Add-ons button (MCP servers / built-in tools / advanced
          // features). Always shown: Self-Review and the tool toggles work
          // on any model (2026-11-10 Add-ons reorganization).
          actions.add(
            _OverflowAction(
              id: 'addons',
              width: normalButtonW,
              builder: () => _CompactIconButton(
                tooltip: l10n.chatInputBarAddonsTooltip,
                icon: Lucide.Shapes,
                active: widget.addonsActive,
                onTap: _wrapToolbarTap(widget.onOpenAddons),
                onLongPress: _wrapToolbarTap(widget.onLongPressAddons),
              ),
              menu: DesktopContextMenuItem(
                icon: Lucide.Shapes,
                label: l10n.chatInputBarAddonsTooltip,
                onTap: _wrapToolbarTap(widget.onOpenAddons),
              ),
            ),
          );

          if (widget.showQuickPhraseButton && widget.onQuickPhrase != null) {
            actions.add(
              _OverflowAction(
                id: 'quickPhrase',
                width: normalButtonW,
                builder: () => _CompactIconButton(
                  tooltip: l10n.chatInputBarQuickPhraseTooltip,
                  icon: Lucide.Zap,
                  onTap: _wrapToolbarTap(widget.onQuickPhrase),
                  onLongPress: _wrapToolbarTap(widget.onLongPressQuickPhrase),
                ),
                menu: DesktopContextMenuItem(
                  icon: Lucide.Zap,
                  label: l10n.chatInputBarQuickPhraseTooltip,
                  onTap: _wrapToolbarTap(widget.onQuickPhrase),
                ),
              ),
            );
          }

          if (widget.onStartDictation != null) {
            actions.add(
              _OverflowAction(
                id: 'dictation',
                width: normalButtonW,
                builder: () => _CompactIconButton(
                  tooltip: l10n.chatInputBarDictationTooltip,
                  icon: Lucide.Mic,
                  onTap: widget.onStartDictation,
                ),
                menu: DesktopContextMenuItem(
                  icon: Lucide.Mic,
                  label: l10n.chatInputBarDictationTooltip,
                  onTap: widget.onStartDictation,
                ),
              ),
            );
          }

          if (widget.onPickCamera != null) {
            actions.add(
              _OverflowAction(
                id: 'camera',
                width: normalButtonW,
                builder: () => _CompactIconButton(
                  tooltip: l10n.bottomToolsSheetCamera,
                  icon: Lucide.Camera,
                  onTap: widget.onPickCamera,
                ),
                menu: DesktopContextMenuItem(
                  icon: Lucide.Camera,
                  label: l10n.bottomToolsSheetCamera,
                  onTap: widget.onPickCamera,
                ),
              ),
            );
          }

          if (widget.onPickPhotos != null) {
            actions.add(
              _OverflowAction(
                id: 'photos',
                width: normalButtonW,
                builder: () => _CompactIconButton(
                  tooltip: l10n.bottomToolsSheetPhotos,
                  icon: Lucide.Image,
                  onTap: widget.onPickPhotos,
                ),
                menu: DesktopContextMenuItem(
                  icon: Lucide.Image,
                  label: l10n.bottomToolsSheetPhotos,
                  onTap: widget.onPickPhotos,
                ),
              ),
            );
          }

          if (widget.onSketch != null) {
            actions.add(
              _OverflowAction(
                id: 'sketch',
                width: normalButtonW,
                builder: () => _CompactIconButton(
                  tooltip: l10n.sketchTooltip,
                  icon: Lucide.Pencil,
                  onTap: widget.onSketch,
                ),
                menu: DesktopContextMenuItem(
                  icon: Lucide.Pencil,
                  label: l10n.sketchTooltip,
                  onTap: widget.onSketch,
                ),
              ),
            );
          }

          if (widget.onUploadFiles != null) {
            actions.add(
              _OverflowAction(
                id: 'upload',
                width: normalButtonW,
                builder: () => _CompactIconButton(
                  tooltip: l10n.bottomToolsSheetUpload,
                  icon: Lucide.Paperclip,
                  onTap: widget.onUploadFiles,
                ),
                menu: DesktopContextMenuItem(
                  icon: Lucide.Paperclip,
                  label: l10n.bottomToolsSheetUpload,
                  onTap: widget.onUploadFiles,
                ),
              ),
            );
          }

          if (widget.supportsReasoning) {
            actions.add(
              _OverflowAction(
                id: 'reasoning',
                width: normalButtonW,
                builder: () => _CompactIconButton(
                  tooltip: l10n.chatInputBarReasoningStrengthTooltip,
                  icon: Lucide.Brain,
                  active: widget.reasoningActive,
                  onTap: widget.onConfigureReasoning,
                  childBuilder: (c) => SvgPicture.asset(
                    'assets/icons/deepthink.svg',
                    width: 24,
                    height: 24,
                    colorFilter: ColorFilter.mode(c, BlendMode.srcIn),
                  ),
                ),
                menu: DesktopContextMenuItem(
                  svgAsset: 'assets/icons/deepthink.svg',
                  label: l10n.chatInputBarReasoningStrengthTooltip,
                  onTap: widget.onConfigureReasoning,
                ),
              ),
            );
          }

          if (widget.onToggleAiTeam != null) {
            actions.add(
              _OverflowAction(
                id: 'aiTeam',
                width: normalButtonW,
                builder: () => _CompactIconButton(
                  tooltip: l10n.chatInputBarAiTeamTooltip,
                  icon: Lucide.Users,
                  active: widget.aiTeamActive,
                  onTap: widget.onToggleAiTeam,
                ),
                menu: DesktopContextMenuItem(
                  icon: Lucide.Users,
                  label: l10n.chatInputBarAiTeamTooltip,
                  onTap: widget.onToggleAiTeam,
                ),
              ),
            );
          }

          if (widget.onToggleInstructionInjection != null) {
            actions.add(
              _OverflowAction(
                id: 'instruction',
                width: normalButtonW,
                builder: () => _CompactIconButton(
                  tooltip: l10n.instructionInjectionTitle,
                  icon: Lucide.Layers,
                  active: widget.instructionInjectionActive,
                  onTap: _wrapToolbarTap(widget.onToggleInstructionInjection),
                  onLongPress: _wrapToolbarTap(widget.onLongPressInstruction),
                ),
                menu: DesktopContextMenuItem(
                  icon: Lucide.Layers,
                  label: l10n.instructionInjectionTitle,
                  onTap: _wrapToolbarTap(widget.onToggleInstructionInjection),
                ),
              ),
            );
          }

          if (widget.onOpenSkills != null) {
            actions.add(
              _OverflowAction(
                id: 'skills',
                width: normalButtonW,
                builder: () => _CompactIconButton(
                  tooltip: l10n.chatInputBarSkillsTooltip,
                  icon: Lucide.WandSparkles,
                  onTap: _wrapToolbarTap(widget.onOpenSkills),
                ),
                menu: DesktopContextMenuItem(
                  icon: Lucide.WandSparkles,
                  label: l10n.chatInputBarSkillsTooltip,
                  onTap: _wrapToolbarTap(widget.onOpenSkills),
                ),
              ),
            );
          }

          if (widget.onVoiceChat != null) {
            actions.add(
              _OverflowAction(
                id: 'voice',
                width: normalButtonW,
                builder: () => _CompactIconButton(
                  tooltip: l10n.voiceChatButtonTooltip,
                  icon: Lucide.AudioWaveform,
                  onTap: widget.onVoiceChat,
                ),
                menu: DesktopContextMenuItem(
                  icon: Lucide.AudioWaveform,
                  label: l10n.voiceChatButtonTooltip,
                  onTap: widget.onVoiceChat,
                ),
              ),
            );
          }

          if (contextActionEnabled) {
            actions.add(
              _OverflowAction(
                id: 'context',
                width: normalButtonW,
                builder: () => Container(
                  key: _contextMgmtAnchorKey,
                  child: _CompactIconButton(
                    tooltip: l10n.contextManagement,
                    icon: Lucide.workflow,
                    onTap: () => _handleContextActionTap(context),
                    childBuilder: widget.contextUsage == null
                        ? null
                        : (c) => ContextUsageButtonIcon(
                            usage: widget.contextUsage!,
                            loading: widget.loading,
                            color: c,
                          ),
                  ),
                ),
                menu: DesktopContextMenuItem(
                  icon: Lucide.workflow,
                  // The overflow row has a compact leading slot; render the
                  // same ring indicator there so the entry never falls back
                  // to the plain workflow icon.
                  iconBuilder: widget.contextUsage == null
                      ? null
                      : (c) => ContextUsageButtonIcon(
                          usage: widget.contextUsage!,
                          loading: widget.loading,
                          color: c,
                          size: 18,
                          strokeWidth: 2.2,
                        ),
                  label: l10n.contextManagement,
                  onTap: () => _handleContextActionTap(context),
                ),
              ),
            );
          }

          if (widget.showOcrButton && widget.onToggleOcr != null) {
            actions.add(
              _OverflowAction(
                id: 'ocr',
                width: normalButtonW,
                builder: () => _CompactIconButton(
                  tooltip: l10n.chatInputBarOcrTooltip,
                  icon: Lucide.Eye,
                  active: widget.ocrActive,
                  onTap: widget.onToggleOcr,
                ),
                menu: DesktopContextMenuItem(
                  icon: Lucide.Eye,
                  label: l10n.chatInputBarOcrTooltip,
                  onTap: widget.onToggleOcr,
                ),
              ),
            );
          }
        } // end of if (!widget.isDictating)

        // Apply user-configured button order and visibility.
        actions.retainWhere((a) => !hiddenIds.contains(a.id));
        actions.sort(
          (a, b) => effectiveOrder
              .indexOf(a.id)
              .compareTo(effectiveOrder.indexOf(b.id)),
        );

        // Compute total width with spacing to see if overflow is needed
        double full = 0;
        for (var i = 0; i < actions.length; i++) {
          if (i > 0) full += spacing;
          full += actions[i].width;
        }

        int visibleCount = actions.length;
        bool useLeftOverflow =
            !widget.showMoreButton; // On desktop, use left overflow

        if (full > maxLeftW) {
          double used = 0;
          visibleCount = 0;
          for (var i = 0; i < actions.length; i++) {
            final add = (visibleCount > 0 ? spacing : 0) + actions[i].width;
            if (used + add <= maxLeftW) {
              used += add;
              visibleCount++;
            } else {
              break;
            }
          }

          if (useLeftOverflow) {
            // Ensure + button fits on the left side
            while (visibleCount > 0 &&
                used + spacing + plusButtonW > maxLeftW) {
              used -= actions[visibleCount - 1].width;
              if (visibleCount - 1 > 0) used -= spacing;
              visibleCount--;
            }
          } else {
            // Ensure items fit on left side (no need to reserve space for left plus)
            while (visibleCount > 0 && used > maxLeftW) {
              used -= actions[visibleCount - 1].width;
              if (visibleCount - 1 > 0) used -= spacing;
              visibleCount--;
            }
          }
        }

        final overflowItems = actions.sublist(visibleCount);
        final menuItems = overflowItems
            .map((e) => e.menu)
            .toList(growable: false);

        final leftChildren = <Widget>[];
        for (var i = 0; i < visibleCount; i++) {
          if (i > 0) leftChildren.add(const SizedBox(width: spacing));
          leftChildren.add(actions[i].builder());
        }

        if (useLeftOverflow && overflowItems.isNotEmpty) {
          if (leftChildren.isNotEmpty) {
            leftChildren.add(const SizedBox(width: spacing));
          }
          leftChildren.add(
            Container(
              key: _leftOverflowAnchorKey,
              child: _CompactIconButton(
                tooltip: l10n.chatInputBarMoreTooltip,
                icon: Lucide.Plus,
                onTap: () {
                  showDesktopAnchoredMenu(
                    context,
                    anchorKey: _leftOverflowAnchorKey,
                    items: menuItems,
                  );
                },
              ),
            ),
          );
        }

        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                child: Row(children: leftChildren),
              ),
            ),
            Row(
              children: widget.isDictating
                  ? [
                      if (widget.isTranscribing) ...[
                        Text(
                          l10n.sttServicesTranscribing,
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.7,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      _CompactIconButton(
                        tooltip: l10n.chatInputBarStopDictationTooltip,
                        icon: Lucide.Square,
                        onTap: widget.onStopDictation,
                      ),
                      const SizedBox(width: 8),
                      _CompactIconButton(
                        tooltip: widget.dictationPaused
                            ? l10n.chatInputBarResumeDictationTooltip
                            : l10n.chatInputBarPauseDictationTooltip,
                        icon: widget.dictationPaused
                            ? Lucide.Play
                            : Lucide.Pause,
                        onTap: widget.onToggleDictationPause,
                      ),
                      const SizedBox(width: 8),
                      _CompactSendButton(
                        enabled: true,
                        onSend: () {
                          widget.onStopDictation?.call();
                          _handleSend();
                        },
                        color: theme.colorScheme.primary,
                        icon: Lucide.ArrowUp,
                      ),
                    ]
                  : [
                      if (widget.showMoreButton) ...[
                        _CompactIconButton(
                          tooltip: AppLocalizations.of(context)!
                              .chatInputBarMoreTooltip,
                          icon: Lucide.Plus,
                          active: widget.moreOpen,
                          onTap: () {
                            _dismissAutocomplete();
                            widget.onMore?.call(menuItems);
                          },
                          childBuilder: (c) => AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            transitionBuilder: (child, anim) =>
                                RotationTransition(
                                  turns: Tween<double>(
                                    begin: 0.85,
                                    end: 1,
                                  ).animate(anim),
                                  child: FadeTransition(
                                    opacity: anim,
                                    child: child,
                                  ),
                                ),
                            child: Icon(
                              widget.moreOpen ? Lucide.X : Lucide.Plus,
                              key: ValueKey(widget.moreOpen ? 'close' : 'add'),
                              size: 24,
                              color: c,
                            ),
                          ),
                        ),
                      ],
                      // Turn queue buttons (plan §3.2/§3.3): [Send now][Queue]
                      // sit left of the stop button while the turn is running;
                      // idle renders nothing (AnimatedSwitcher avoids a jump).
                      // Queue (recoverable) sits against stop to absorb panic
                      // mis-taps; Send now stays at the cluster edge.
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        transitionBuilder: (child, anim) => FadeTransition(
                          opacity: anim,
                          child: ScaleTransition(scale: anim, child: child),
                        ),
                        child: (showQueueButton || showSendNowButton)
                            ? Row(
                                key: const ValueKey('queue-cluster'),
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (showSendNowButton) ...[
                                    const SizedBox(width: 8),
                                    _buildSendNowButton(l10n),
                                  ],
                                  if (showQueueButton) ...[
                                    const SizedBox(width: 8),
                                    _ComposerQueueButton(
                                      key: const ValueKey(
                                        'composer-queue-button',
                                      ),
                                      tooltip: l10n.composerQueueTooltip,
                                      onTap: _handleQueueSubmit,
                                    ),
                                  ],
                                ],
                              )
                            : const SizedBox.shrink(
                                key: ValueKey('queue-cluster-empty'),
                              ),
                      ),
                      if (widget.showMoreButton ||
                          showQueueButton ||
                          showSendNowButton)
                        const SizedBox(width: 8),
                      _CompactSendButton(
                        enabled:
                            (hasText || hasImages || hasDocs) &&
                            !widget.loading,
                        loading: widget.loading,
                        onSend: _handleSend,
                        onStop: widget.loading ? widget.onStop : null,
                        color: theme.colorScheme.primary,
                        icon: Lucide.ArrowUp,
                        loadingColor: _composerStopColor(theme),
                        loadingForeground: Colors.white,
                      ),
                    ],
            ),
          ],
        );
      },
    );
  }

  // Opens the image aspect-ratio picker: bottom sheet on mobile, anchored
  // popover on desktop. Writes the selection via SettingsProvider.
  Future<void> _showImageRatioPicker(
    BuildContext context, {
    required String current,
    required ValueChanged<String> onSelected,
  }) async {
    final isDesktop =
        Platform.isWindows || Platform.isLinux || Platform.isMacOS;
    if (!isDesktop) {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (ctx) =>
            _ImageRatioOptionsSheet(current: current, onSelected: onSelected),
      );
      return;
    }
    final shown = await _showImageRatioPopover(
      context,
      current: current,
      onSelected: onSelected,
    );
    // Overflowed (button hidden behind the `+` menu) -> anchored popover has no
    // anchor, fall back to a centered dialog.
    if (shown || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: _ImageRatioOptionsSheet(
          current: current,
          onSelected: onSelected,
        ),
      ),
    );
  }

  Future<bool> _showImageRatioPopover(
    BuildContext context, {
    required String current,
    required ValueChanged<String> onSelected,
  }) async {
    final overlay = Overlay.of(context);
    if (overlay == null) return false;
    final keyContext = _imageRatioAnchorKey.currentContext;
    if (keyContext == null) return false;
    final box = keyContext.findRenderObject() as RenderBox?;
    if (box == null) return false;
    final offset = box.localToGlobal(Offset.zero);
    final size = box.size;
    final anchorRect = Rect.fromLTWH(
      offset.dx,
      offset.dy,
      size.width,
      size.height,
    );
    final completer = Completer<void>();
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) => _ImageRatioPopover(
        anchorRect: anchorRect,
        current: current,
        onSelect: (r) {
          try {
            entry.remove();
          } catch (_) {}
          if (!completer.isCompleted) completer.complete();
          onSelected(r);
        },
        onClose: () {
          try {
            entry.remove();
          } catch (_) {}
          if (!completer.isCompleted) completer.complete();
        },
      ),
    );
    overlay.insert(entry);
    await completer.future;
    return true;
  }

  String _inferMimeByExtension(String name) {
    final lower = name.toLowerCase();
    // Audio (multimodal plan §7 F2 — audio must not become text/plain).
    if (lower.endsWith('.mp3')) return 'audio/mpeg';
    if (lower.endsWith('.m4a')) return 'audio/mp4';
    if (lower.endsWith('.wav')) return 'audio/wav';
    if (lower.endsWith('.aac')) return 'audio/aac';
    if (lower.endsWith('.ogg') || lower.endsWith('.oga')) return 'audio/ogg';
    if (lower.endsWith('.opus')) return 'audio/opus';
    if (lower.endsWith('.flac')) return 'audio/flac';
    if (lower.endsWith('.aiff') || lower.endsWith('.aif')) return 'audio/aiff';
    if (lower.endsWith('.amr')) return 'audio/amr';
    if (lower.endsWith('.pcm')) return 'audio/pcm';
    // Video
    if (lower.endsWith('.mp4')) return 'video/mp4';
    if (lower.endsWith('.mov')) return 'video/quicktime';
    if (lower.endsWith('.mpeg') || lower.endsWith('.mpg')) return 'video/mpeg';
    if (lower.endsWith('.avi')) return 'video/x-msvideo';
    if (lower.endsWith('.mkv')) return 'video/x-matroska';
    if (lower.endsWith('.flv')) return 'video/x-flv';
    if (lower.endsWith('.wmv')) return 'video/x-ms-wmv';
    if (lower.endsWith('.webm')) return 'video/webm';
    if (lower.endsWith('.3gp') || lower.endsWith('.3gpp')) return 'video/3gpp';
    // Documents / text
    if (lower.endsWith('.pdf')) return 'application/pdf';
    if (lower.endsWith('.docx')) {
      return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
    }
    if (lower.endsWith('.xlsx')) {
      return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
    }
    if (lower.endsWith('.xls')) return 'application/vnd.ms-excel';
    if (lower.endsWith('.ppt')) return 'application/vnd.ms-powerpoint';
    if (lower.endsWith('.csv')) return 'text/csv';
    if (lower.endsWith('.json')) return 'application/json';
    if (lower.endsWith('.js')) return 'application/javascript';
    if (lower.endsWith('.txt') ||
        lower.endsWith('.md') ||
        lower.endsWith('.markdown') ||
        lower.endsWith('.mdx')) {
      return 'text/plain';
    }
    if (lower.endsWith('.html') || lower.endsWith('.htm')) return 'text/html';
    if (lower.endsWith('.xml')) return 'application/xml';
    if (lower.endsWith('.yml') || lower.endsWith('.yaml')) {
      return 'application/x-yaml';
    }
    if (lower.endsWith('.py')) return 'text/x-python';
    if (lower.endsWith('.java')) return 'text/x-java-source';
    if (lower.endsWith('.kt') || lower.endsWith('.kts')) return 'text/x-kotlin';
    if (lower.endsWith('.dart')) return 'text/x-dart';
    if (lower.endsWith('.ts')) return 'text/typescript';
    if (lower.endsWith('.tsx')) return 'text/tsx';
    return 'application/octet-stream';
  }

  bool _isImageExtension(String name) {
    final lower = name.toLowerCase();
    return lower.endsWith('.png') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.gif') ||
        lower.endsWith('.webp') ||
        lower.endsWith('.heic') ||
        lower.endsWith('.heif');
  }

  Future<List<String>> _persistClipboardImages(List<String> srcPaths) async {
    try {
      final dir = await AppDirectories.getUploadDirectory();
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      final out = <String>[];
      int i = 0;
      for (var raw in srcPaths) {
        try {
          // Normalize path (strip file:// if present)
          final src = raw.startsWith('file://') ? raw.substring(7) : raw;
          // If already under upload directory, just keep it
          if (src.contains('/upload/') || src.contains('\\upload\\')) {
            out.add(src);
            continue;
          }
          final ext = p.extension(src).isNotEmpty ? p.extension(src) : '.png';
          final name =
              'paste_${DateTime.now().millisecondsSinceEpoch}_${i++}$ext';
          final destPath = p.join(dir.path, name);
          final from = File(src);
          if (await from.exists()) {
            await File(destPath).writeAsBytes(await from.readAsBytes());
            // Best-effort cleanup of the temporary source
            try {
              await from.delete();
            } catch (_) {}
            out.add(destPath);
          }
        } catch (_) {
          // skip single file errors
        }
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  void _moveCaret(int dir, {bool extend = false, bool byWord = false}) {
    final text = _controller.text;
    if (text.isEmpty) return;
    TextSelection sel = _controller.selection;
    if (!sel.isValid) {
      final off = dir < 0 ? text.length : 0;
      _controller.selection = TextSelection.collapsed(offset: off);
      return;
    }

    int nextOffset(int from, int direction) {
      if (!byWord) return (from + direction).clamp(0, text.length);
      // Move by simple word boundary: skip whitespace; then skip non-whitespace
      int i = from;
      if (direction < 0) {
        // Move left
        while (i > 0 && text[i - 1].trim().isEmpty) {
          i--;
        }
        while (i > 0 && text[i - 1].trim().isNotEmpty) {
          i--;
        }
      } else {
        // Move right
        while (i < text.length && text[i].trim().isEmpty) {
          i++;
        }
        while (i < text.length && text[i].trim().isNotEmpty) {
          i++;
        }
      }
      return i.clamp(0, text.length);
    }

    if (extend) {
      final newExtent = nextOffset(sel.extentOffset, dir);
      _controller.selection = sel.copyWith(extentOffset: newExtent);
    } else {
      final base = dir < 0 ? sel.start : sel.end;
      final collapsed = nextOffset(base, dir);
      _controller.selection = TextSelection.collapsed(offset: collapsed);
    }
    setState(() {});
  }

  Widget _buildAutocompleteOverlay(
    BuildContext context, {
    double? layoutAnchorWidth,
  }) {
    final trigger = _autocompleteTrigger;
    if (trigger == null) return const SizedBox.shrink();

    final settings = context.watch<SettingsProvider>();
    final subagentsEnabled = settings.isWorkspaceToolEnabled(
      spawnSubagentToolName,
    );
    if (trigger.kind == ComposerAutocompleteKind.subagent &&
        !subagentsEnabled) {
      return const SizedBox.shrink();
    }

    final skills = trigger.kind == ComposerAutocompleteKind.skill
        ? filterAutocompleteSkills(widget.autocompleteSkills, trigger.query)
        : const <SkillDefinition>[];
    final subagents = trigger.kind == ComposerAutocompleteKind.subagent
        ? filterAutocompleteSubagents(settings.subagentProfiles, trigger.query)
        : const <SubagentProfile>[];
    final conversations = trigger.kind == ComposerAutocompleteKind.conversation
        ? filterAutocompleteConversations(
            _autocompleteConversations,
            trigger.query,
          )
        : const <ConversationMentionInfo>[];
    final showConversationsEntry = _showConversationsEntry(trigger);

    final media = MediaQuery.of(context);
    final screen = media.size;
    final isMobileLayout = screen.width < AppBreakpoints.tablet;

    final box =
        _composerAnchorKey.currentContext?.findRenderObject() as RenderBox?;
    double anchorWidth =
        layoutAnchorWidth ?? math.max(0.0, screen.width - AppSpacing.sm * 2);
    double topY = screen.height * 0.6;
    if (box != null && box.hasSize) {
      anchorWidth = layoutAnchorWidth ?? box.size.width;
      topY = box.localToGlobal(Offset.zero).dy;
    }

    const double floatingGap = 8.0;
    final double maxAllowedWidth = math.max(0.0, screen.width - 16.0);
    final double width = anchorWidth.clamp(0.0, maxAllowedWidth).toDouble();
    final availableAbove = topY - floatingGap - media.padding.top - 12.0;
    // Cap by screen fraction (70% desktop / 60% mobile), then by the real
    // space above the composer when that space exceeds the floor (keyboard
    // open); the floors keep tiny layouts readable when space is smaller.
    final maxHeight = isMobileLayout
        ? math.min(screen.height * 0.6, math.max(96.0, availableAbove))
        : math.min(screen.height * 0.7, math.max(120.0, availableAbove));

    final itemsCount = switch (trigger.kind) {
      ComposerAutocompleteKind.skill => skills.length,
      ComposerAutocompleteKind.subagent =>
        subagents.length + (showConversationsEntry ? 1 : 0),
      ComposerAutocompleteKind.conversation => conversations.length,
    };
    final clampedIndex = itemsCount == 0
        ? 0
        : _autocompleteIndex.clamp(0, itemsCount - 1);

    return Align(
      alignment: Alignment.topLeft,
      child: CompositedTransformFollower(
        link: _composerLayerLink,
        showWhenUnlinked: false,
        targetAnchor: Alignment.topCenter,
        followerAnchor: Alignment.bottomCenter,
        offset: const Offset(0, -floatingGap),
        child: SizedBox(
          width: width,
          child: ComposerAutocompleteMenu(
            kind: trigger.kind,
            query: trigger.query,
            skills: skills,
            subagents: subagents,
            conversations: conversations,
            selectedIndex: clampedIndex,
            isMobileLayout: isMobileLayout,
            maxHeight: maxHeight,
            onHoverIndex: (index) {
              if (_autocompleteIndex != index && mounted) {
                setState(() => _autocompleteIndex = index);
              }
            },
            onSelectSkill: _selectAutocompleteSkill,
            onSelectSubagent: _selectAutocompleteSubagent,
            onSelectConversation: _selectAutocompleteConversation,
            showConversationsEntry: showConversationsEntry,
            onSelectConversationsEntry: _openAutocompleteConversationMenu,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hasText = _controller.text.trim().isNotEmpty;
    _lastHasText = hasText;
    _lastShowExpandButton = _showExpandButton;
    _lastSendNowBlockReason = _computeSendNowBlockReason();
    final hasImages = _images.isNotEmpty;
    final hasDocs = _docs.isNotEmpty;
    final size = MediaQuery.sizeOf(context);
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final bool isMobileLayout = size.width < AppBreakpoints.tablet;
    final double visibleHeight = size.height - viewInsets.bottom;
    final double attachmentsHeight =
        (hasDocs ? 48 + AppSpacing.xs : 0) +
        (hasImages ? 64 + AppSpacing.xs : 0);
    const double baseChromeHeight = 120; // padding + action row + chrome buffer
    double maxInputHeight = double.infinity;
    if (isMobileLayout) {
      final double available =
          visibleHeight - attachmentsHeight - baseChromeHeight;
      final double softCap = visibleHeight * 0.45;
      if (available > 0) {
        maxInputHeight = math.min(softCap, available);
        maxInputHeight = math.min(available, math.max(80.0, maxInputHeight));
      } else {
        maxInputHeight = math.max(80.0, softCap);
      }
    }
    // Cap text field height on mobile so expanded input stays above the keyboard.
    final BoxConstraints textFieldConstraints =
        (isMobileLayout && maxInputHeight.isFinite && maxInputHeight > 0)
        ? BoxConstraints(maxHeight: maxInputHeight)
        : const BoxConstraints();

    return SafeArea(
      top: false,
      left: false,
      right: false,
      bottom: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.sm,
          AppSpacing.xxs,
          AppSpacing.sm,
          AppSpacing.sm,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final layoutAnchorWidth =
                constraints.hasBoundedWidth && constraints.maxWidth > 0
                ? constraints.maxWidth
                : null;
            return OverlayPortal(
              controller: _autocompleteOverlayController,
              overlayChildBuilder: (overlayContext) =>
                  _buildAutocompleteOverlay(
                    overlayContext,
                    layoutAnchorWidth: layoutAnchorWidth,
                  ),
              child: CompositedTransformTarget(
                link: _composerLayerLink,
                key: _composerAnchorKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_isVideoMode)
                      _buildVideoParamRow(
                        context,
                        AppLocalizations.of(context)!,
                        theme,
                        widget.videoCapabilities!,
                        _currentVideoDraft() ?? const VideoComposerDraft(),
                      ),
                    // File attachments (if any)
                    if (hasDocs) ...[
                      SizedBox(
                        height: 48,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _docs.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (context, idx) {
                            final d = _docs[idx];
                            final docKind = attachmentKindFor(
                              d.mime,
                              d.fileName,
                            );
                            final isAudio = docKind == AttachmentKind.audio;
                            final isVideo = docKind == AttachmentKind.video;
                            final unsupportedAudio =
                                isAudio && !widget.audioInputSupported;
                            final unsupportedVideo =
                                isVideo && !widget.videoInputSupported;
                            final removeButton = GestureDetector(
                              onTap: () async {
                                setState(() => _docs.removeAt(idx));
                                // Best-effort delete the persisted attachment. Async so
                                // the UI isolate is never blocked (§5.1-6).
                                try {
                                  final f = File(
                                    SandboxPathResolver.fix(d.path),
                                  );
                                  if (await f.exists()) await f.delete();
                                } catch (_) {}
                              },
                              child: const Icon(Icons.close, size: 16),
                            );
                            if (isAudio) {
                              return Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AudioClipPlayer(
                                    path: d.path,
                                    fileName: d.fileName,
                                    compact: true,
                                  ),
                                  if (unsupportedAudio)
                                    Padding(
                                      padding: const EdgeInsets.only(left: 2),
                                      child: Tooltip(
                                        message:
                                            AppLocalizations.of(
                                              context,
                                            )?.attachmentNotSupportedByModel ??
                                            '',
                                        child: Icon(
                                          Icons.warning_amber_rounded,
                                          size: 15,
                                          color: theme.colorScheme.error,
                                        ),
                                      ),
                                    ),
                                  const SizedBox(width: 2),
                                  removeButton,
                                ],
                              );
                            }
                            return _ComposerDocChip(
                              path: d.path,
                              fileName: d.fileName,
                              removeButton: removeButton,
                              icon: isVideo ? Lucide.Video : null,
                              warningTooltip: unsupportedVideo
                                  ? (AppLocalizations.of(
                                          context,
                                        )?.attachmentVideoNotSupportedByModel ??
                                        '')
                                  : null,
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                    ],
                    // Image previews (if any)
                    if (hasImages) ...[
                      SizedBox(
                        height: 64,
                        child: ListView.separated(
                          padding: const EdgeInsets.only(bottom: 6),
                          scrollDirection: Axis.horizontal,
                          itemCount: _images.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (context, idx) {
                            final path = _images[idx];
                            final onAnnotate = widget.onAnnotateImage;
                            Widget thumbnail = ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.file(
                                File(path),
                                width: 64,
                                height: 64,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  width: 64,
                                  height: 64,
                                  color: Colors.black12,
                                  child: const Icon(Icons.broken_image),
                                ),
                              ),
                            );
                            if (onAnnotate != null) {
                              final label = l10n.sketchAnnotateTooltip;
                              thumbnail = Semantics(
                                button: true,
                                label: label,
                                child: Tooltip(
                                  message: label,
                                  excludeFromSemantics: true,
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => onAnnotate(idx),
                                    child: thumbnail,
                                  ),
                                ),
                              );
                            }
                            return Stack(
                              clipBehavior: Clip.none,
                              children: [
                                thumbnail,
                                Positioned(
                                  right: -6,
                                  top: -6,
                                  child: GestureDetector(
                                    onTap: () => _removeImageAt(idx),
                                    child: Container(
                                      width: 22,
                                      height: 22,
                                      decoration: BoxDecoration(
                                        color: Colors.black.withOpacity(0.6),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.close,
                                        size: 14,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                    ],
                    // Main input container with iOS-like frosted glass effect
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: BackdropFilter(
                        filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                        child: Container(
                          decoration: BoxDecoration(
                            // Translucent background over blurred content
                            color: isDark
                                ? Colors.white.withOpacity(0.06)
                                : Colors.white.withOpacity(0.07),
                            borderRadius: BorderRadius.circular(20),
                            // Use previous gray border for better contrast on white
                            border: Border.all(
                              color: isDark
                                  ? Colors.white.withOpacity(0.10)
                                  : theme.colorScheme.outline.withOpacity(0.20),
                              width: 1,
                            ),
                          ),
                          child: Column(
                            children: [
                              if (widget.isEditing) ...[
                                Container(
                                  margin: const EdgeInsets.fromLTRB(
                                    10,
                                    8,
                                    10,
                                    2,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? Colors.white.withOpacity(0.08)
                                        : Colors.black.withOpacity(0.05),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Lucide.Pencil,
                                        size: 15,
                                        color: theme.colorScheme.onSurface
                                            .withOpacity(0.7),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        l10n.messageEditPageTitle,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: theme.colorScheme.onSurface
                                              .withOpacity(0.85),
                                        ),
                                      ),
                                      const Spacer(),
                                      GestureDetector(
                                        onTap: () {
                                          Haptics.light();
                                          widget.onCancelEdit?.call();
                                        },
                                        behavior: HitTestBehavior.opaque,
                                        child: Padding(
                                          padding: const EdgeInsets.all(2.0),
                                          child: Icon(
                                            Lucide.X,
                                            size: 16,
                                            color: theme.colorScheme.onSurface
                                                .withOpacity(0.7),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              // Input field with expand/collapse button
                              Stack(
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      AppSpacing.md,
                                      AppSpacing.xxs,
                                      AppSpacing.md,
                                      AppSpacing.xs,
                                    ),
                                    child: ConstrainedBox(
                                      constraints: textFieldConstraints,
                                      // EditableText wraps PasteTextIntent in Action.overridable, so this
                                      // ancestor Actions overrides TextField keyboard/shortcut paste.
                                      child: Actions(
                                        actions: <Type, Action<Intent>>{
                                          PasteTextIntent:
                                              CallbackAction<PasteTextIntent>(
                                                onInvoke: (PasteTextIntent intent) {
                                                  if (_isComposingActive) {
                                                    return null;
                                                  }
                                                  unawaited(
                                                    _handlePasteFromClipboard(),
                                                  );
                                                  return null;
                                                },
                                              ),
                                        },
                                        child: TextField(
                                          controller: _controller,
                                          focusNode: _effectiveFocusNode,
                                          onChanged: _onTextChanged,
                                          contentInsertionConfiguration:
                                              _contentInsertionConfiguration,
                                          minLines: 1,
                                          maxLines: _isExpanded ? 25 : 5,
                                          // On iOS, show "Send" on the return key and submit on tap.
                                          // Still keep multiline so pasted text preserves line breaks.
                                          keyboardType: TextInputType.multiline,
                                          textInputAction: Platform.isIOS
                                              ? TextInputAction.send
                                              : TextInputAction.newline,
                                          onSubmitted: Platform.isIOS
                                              ? (_) => _handleSend()
                                              : null,
                                          // Custom context menu: use instance method to avoid flickering
                                          // caused by recreating the callback on every build.
                                          // See: https://github.com/flutter/flutter/issues/150551
                                          contextMenuBuilder: _buildContextMenu,
                                          autofocus: false,
                                          decoration: InputDecoration(
                                            hintText: _hint(context),
                                            hintStyle: TextStyle(
                                              color: theme.colorScheme.onSurface
                                                  .withOpacity(0.45),
                                            ),
                                            border: InputBorder.none,
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                  vertical: 2,
                                                ),
                                          ),
                                          style: TextStyle(
                                            color: theme.colorScheme.onSurface,
                                            fontSize:
                                                (Platform.isWindows ||
                                                    Platform.isLinux ||
                                                    Platform.isMacOS)
                                                ? 14
                                                : 15,
                                          ),
                                          cursorColor:
                                              theme.colorScheme.primary,
                                        ),
                                      ),
                                    ),
                                  ),
                                  // Expand/Collapse icon button (only shown when 3+ lines)
                                  if (_showExpandButton)
                                    Positioned(
                                      top: 10,
                                      right: 12,
                                      child: GestureDetector(
                                        onTap: () {
                                          setState(
                                            () => _isExpanded = !_isExpanded,
                                          );
                                          _ensureCaretVisible();
                                        },
                                        child: Icon(
                                          _isExpanded
                                              ? Lucide.ChevronsDownUp
                                              : Lucide.ChevronsUpDown,
                                          size: 16,
                                          color: theme.colorScheme.onSurface
                                              .withOpacity(0.45),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              // Bottom buttons row (no divider)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  AppSpacing.xs,
                                  0,
                                  AppSpacing.xs,
                                  AppSpacing.xs,
                                ),
                                child: _buildResponsiveBottomRow(
                                  context,
                                  hasText,
                                  hasImages,
                                  hasDocs,
                                  theme,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// ============================================================================
// Image aspect-ratio picker (bottom sheet / anchored popover)
// ============================================================================

class _ImageRatioOption {
  const _ImageRatioOption(this.ratio, this.aspect, this.label);

  final String ratio; // e.g. '16:9'
  final double aspect; // width / height
  final String label;
}

List<_ImageRatioOption> _imageRatioOptions(AppLocalizations l10n) => [
  _ImageRatioOption('auto', 0, l10n.imageRatioOptionAuto),
  _ImageRatioOption('1:1', 1.0, l10n.imageRatioOption1x1),
  _ImageRatioOption('3:4', 3 / 4, l10n.imageRatioOption3x4),
  _ImageRatioOption('4:3', 4 / 3, l10n.imageRatioOption4x3),
  _ImageRatioOption('2:3', 2 / 3, l10n.imageRatioOption2x3),
  _ImageRatioOption('3:2', 3 / 2, l10n.imageRatioOption3x2),
  _ImageRatioOption('16:9', 16 / 9, l10n.imageRatioOption16x9),
  _ImageRatioOption('9:16', 9 / 16, l10n.imageRatioOption9x16),
];

/// Localized display label for a ratio value (e.g. 'auto' -> "Auto (follow
/// source)"); falls back to the raw value when unknown.
String _imageRatioDisplayLabel(AppLocalizations l10n, String ratio) {
  for (final o in _imageRatioOptions(l10n)) {
    if (o.ratio == ratio) return o.label;
  }
  return ratio;
}

class _ImageRatioPreviewBox extends StatelessWidget {
  const _ImageRatioPreviewBox({required this.aspect});

  final double aspect;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const double height = 16;
    if (aspect <= 0) {
      // "Auto (follow source)" — square box with an "A" hint.
      return Container(
        width: height,
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border.all(color: cs.onSurface.withOpacity(0.4), width: 1),
          borderRadius: BorderRadius.circular(2),
        ),
        child: Text(
          'A',
          style: TextStyle(
            fontSize: 10,
            height: 1,
            color: cs.onSurface.withOpacity(0.6),
          ),
        ),
      );
    }
    return Container(
      width: math.max(height * aspect, 8),
      height: height,
      decoration: BoxDecoration(
        border: Border.all(color: cs.onSurface.withOpacity(0.4), width: 1),
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}

class _ImageRatioOptionRow extends StatelessWidget {
  const _ImageRatioOptionRow({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final _ImageRatioOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            _ImageRatioPreviewBox(aspect: option.aspect),
            const SizedBox(width: 12),
            Expanded(
              child: Text(option.label, style: const TextStyle(fontSize: 14)),
            ),
            if (selected) Icon(Lucide.Check, size: 18, color: cs.primary),
          ],
        ),
      ),
    );
  }
}

class _ImageRatioOptionsSheet extends StatelessWidget {
  const _ImageRatioOptionsSheet({
    required this.current,
    required this.onSelected,
  });

  final String current;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final options = _imageRatioOptions(l10n);
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  l10n.chatInputBarImageRatioTooltip,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              for (final o in options)
                _ImageRatioOptionRow(
                  option: o,
                  selected: o.ratio == current,
                  onTap: () {
                    Navigator.of(context).pop();
                    onSelected(o.ratio);
                  },
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

class _ImageRatioPopover extends StatelessWidget {
  const _ImageRatioPopover({
    required this.anchorRect,
    required this.current,
    required this.onSelect,
    required this.onClose,
  });

  final Rect anchorRect;
  final String current;
  final ValueChanged<String> onSelect;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final options = _imageRatioOptions(l10n);
    final screen = MediaQuery.of(context).size;
    const double panelWidth = 220;
    final double left = (anchorRect.center.dx - panelWidth / 2).clamp(
      8.0,
      screen.width - panelWidth - 8.0,
    );
    // The input bar sits at the bottom of the window, so the panel usually has
    // no room below the anchor: open upward (above the button) whenever the
    // space below is smaller than the estimated panel height.
    const double gap = 6.0;
    final double panelHeight = options.length * 40.0 + 12.0;
    final double spaceBelow = screen.height - anchorRect.bottom;
    final bool openUp = spaceBelow < panelHeight + gap;
    final double maxTop = screen.height - panelHeight - 8.0;
    final double top = openUp
        ? (anchorRect.top - gap - panelHeight).clamp(
            8.0,
            maxTop < 8.0 ? 8.0 : maxTop,
          )
        : anchorRect.bottom + gap;

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: onClose,
          ),
        ),
        Positioned(
          left: left,
          top: top,
          width: panelWidth,
          child: Material(
            color: Colors.transparent,
            child: Container(
              decoration: BoxDecoration(
                color: cs.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: cs.outlineVariant.withOpacity(0.5)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.18),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final o in options)
                    _ImageRatioOptionRow(
                      option: o,
                      selected: o.ratio == current,
                      onTap: () => onSelect(o.ratio),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// Internal data model for responsive overflow actions on desktop
class _OverflowAction {
  final String id;
  final double width;
  final Widget Function() builder;
  final DesktopContextMenuItem menu;
  const _OverflowAction({
    required this.id,
    required this.width,
    required this.builder,
    required this.menu,
  });
}

// New compact button for the integrated input bar
class _CompactIconButton extends StatelessWidget {
  const _CompactIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.onLongPress,
    this.tooltip,
    this.active = false,
    this.child,
    this.childBuilder,
    this.modelIcon = false,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? tooltip;
  final bool active;

  final Widget? child;
  final Widget Function(Color color)? childBuilder;
  final bool modelIcon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final fgColor = active
        ? theme.colorScheme.primary
        : (isDark ? Colors.white70 : Colors.black54);
    final bool isDesktop =
        Platform.isWindows || Platform.isLinux || Platform.isMacOS;

    // Keep overall button size constant. For model icon with child, enlarge child slightly
    // and reduce padding so (2*padding + childSize) stays unchanged.
    final bool isModelChild = modelIcon && child != null;
    final double iconSize = 24.0; // default glyph size
    final double childSize = isModelChild
        ? 36.0
        : iconSize; // enlarge circle a bit more
    final double padding = isModelChild
        ? 1.0
        : 4.0; // keep total ~38px for model (2*1 + 36)

    final button = IosIconButton(
      size: isModelChild ? childSize : iconSize,
      padding: EdgeInsets.all(padding),
      onTap: onTap,
      // Disable long press on desktop platforms
      onLongPress: isDesktop ? null : onLongPress,
      color: fgColor,
      builder: childBuilder != null
          ? (c) => SizedBox(
              width: childSize,
              height: childSize,
              child: childBuilder!(c),
            )
          : (child != null
                ? (_) => SizedBox(
                    width: childSize,
                    height: childSize,
                    child: child,
                  )
                : null),
      icon: child == null && childBuilder == null ? icon : null,
    );

    if (tooltip == null) {
      return button;
    }

    return Tooltip(
      message: tooltip!,
      waitDuration: const Duration(milliseconds: 350),
      child: Semantics(tooltip: tooltip!, child: button),
    );
  }
}

// Keep original button for compatibility if needed elsewhere
class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    required this.icon,
    this.onTap,
    this.tooltip,
    this.active = false,
    this.child,
    this.padding,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final bool active;
  final Widget? child;
  final double? padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = active
        ? theme.colorScheme.primary.withOpacity(0.12)
        : Colors.transparent;
    final fgColor = active
        ? theme.colorScheme.primary
        : (isDark ? Colors.white : Colors.black87);

    final button = AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: const ShapeDecoration(shape: CircleBorder()),
      child: Material(
        color: bgColor,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(padding ?? 10),
            child: child ?? Icon(icon, size: 22, color: fgColor),
          ),
        ),
      ),
    );

    // Avoid Material Tooltip's ticker conflicts on some platforms; use semantics-only tooltip
    return tooltip == null
        ? button
        : Semantics(tooltip: tooltip!, child: button);
  }
}

// New compact send button for the integrated input bar
class _CompactSendButton extends StatelessWidget {
  const _CompactSendButton({
    required this.enabled,
    required this.onSend,
    required this.color,
    required this.icon,
    this.loading = false,
    this.onStop,
    this.loadingColor,
    this.loadingForeground,
  });

  final bool enabled;
  final bool loading;
  final VoidCallback onSend;
  final VoidCallback? onStop;
  final Color color;
  final IconData icon;

  /// Stop-state overrides. The running composer paints a muted red circle
  /// with a white square so "abort" reads at a glance in both themes without
  /// out-shouting the rest of the cluster.
  final Color? loadingColor;
  final Color? loadingForeground;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final Color bg;
    final Color fg;
    if (loading) {
      bg = loadingColor ?? color;
      fg = loadingForeground ?? (isDark ? Colors.black : Colors.white);
    } else if (enabled) {
      bg = color;
      fg = isDark ? Colors.black : Colors.white;
    } else {
      bg = isDark ? Colors.white12 : Colors.grey.shade300.withOpacity(0.84);
      fg = isDark ? Colors.white70 : Colors.grey.shade600;
    }

    return Material(
      color: bg,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: loading ? onStop : (enabled ? onSend : null),
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            transitionBuilder: (child, anim) => ScaleTransition(
              scale: anim,
              child: FadeTransition(opacity: anim, child: child),
            ),
            child: loading
                ? SvgPicture.asset(
                    key: const ValueKey('stop'),
                    'assets/icons/stop.svg',
                    width: 22,
                    height: 22,
                    colorFilter: ColorFilter.mode(fg, BlendMode.srcIn),
                  )
                : Icon(icon, key: const ValueKey('send'), size: 22, color: fg),
          ),
        ),
      ),
    );
  }
}

/// Stop accent for the running composer. `colorScheme.error` is a pale pink
/// in dark mode (#FFB4AB) and reads as disabled on a filled button, so the
/// stop circle uses a dedicated red with a white glyph in both themes. The
/// red is deliberately muted (#A8454C / #BC5B61) so abort stays identifiable
/// without out-shouting the rest of the cluster; the light value is kept deep
/// enough for the white square to stay legible (~4.4:1).
Color _composerStopColor(ThemeData theme) => theme.brightness == Brightness.dark
    ? const Color(0xFFA8454C)
    : const Color(0xFFBC5B61);

/// Shared shell for the composer's Send now / Queue buttons — the circle
/// Material, ripple, tooltip and semantics live here once; the 32 px footprint
/// comes from the caller's 19 px glyph plus the 6.5 padding. Stop keeps its own
/// `_CompactSendButton` shell.
class _ComposerCircleButton extends StatelessWidget {
  const _ComposerCircleButton({
    required this.tooltip,
    required this.backgroundColor,
    required this.child,
    this.onTap,
  });

  final String tooltip;
  final Color backgroundColor;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: backgroundColor,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(6.5), child: child),
      ),
    );

    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 350),
      child: Semantics(tooltip: tooltip, child: button),
    );
  }
}

/// Queue (turn queue plan §3.2): the filled primary circle carrying the plus
/// glyph — the default submit during a run (Enter) — same 32 px footprint as
/// the send / stop buttons.
class _ComposerQueueButton extends StatelessWidget {
  const _ComposerQueueButton({super.key, required this.tooltip, this.onTap});

  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    // Match the send / stop glyph rule exactly (black on light primaries in
    // dark mode, white otherwise) rather than `onPrimary`, whose dark values
    // can be a navy tint rather than the black used by the send button.
    final fg = isDark ? Colors.black : Colors.white;

    return _ComposerCircleButton(
      tooltip: tooltip,
      backgroundColor: primary,
      onTap: onTap,
      child: Icon(Lucide.Plus, size: 19, color: fg),
    );
  }
}

/// Send now (turn queue plan §3.2): a neutral gray disc carrying the
/// return-arrow glyph (`assets/icons/send_now.svg`) — same 32 px footprint as
/// the send / stop buttons, muted when the steer gate blocks it. The gray
/// shell demotes the accelerator so the filled Queue (the Enter default)
/// remains the cluster's only primary circle.
class _ComposerSendNowButton extends StatelessWidget {
  const _ComposerSendNowButton({
    super.key,
    required this.tooltip,
    required this.enabled,
    this.onTap,
  });

  final String tooltip;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;
    final primary = theme.colorScheme.primary;
    // Neutral gray disc with a primary glyph — the approved matrix pick:
    // send now is the demoted accelerator, queue keeps the filled primary
    // circle, stop the muted red. Muted glyph when the steer gate blocks it.
    final bg = isDark
        ? Colors.white.withValues(alpha: 0.13)
        : Colors.black.withValues(alpha: 0.07);
    final fg = enabled ? primary : onSurface.withValues(alpha: 0.45);

    return _ComposerCircleButton(
      tooltip: tooltip,
      backgroundColor: bg,
      onTap: enabled ? onTap : null,
      child: SvgPicture.asset(
        'assets/icons/send_now.svg',
        width: 19,
        height: 19,
        colorFilter: ColorFilter.mode(fg, BlendMode.srcIn),
      ),
    );
  }
}

/// Composer chip for a non-audio document. Checks availability
/// asynchronously and renders a greyed "unavailable" state for missing files
/// (deleted upload, restored backup without `includeFiles`, stale path).
class _ComposerDocChip extends StatefulWidget {
  const _ComposerDocChip({
    required this.path,
    required this.fileName,
    required this.removeButton,
    this.icon,
    this.warningTooltip,
  });

  final String path;
  final String fileName;
  final Widget removeButton;
  final IconData? icon;
  final String? warningTooltip;

  @override
  State<_ComposerDocChip> createState() => _ComposerDocChipState();
}

class _ComposerDocChipState extends State<_ComposerDocChip> {
  bool? _available;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    var ok = false;
    try {
      ok = await File(SandboxPathResolver.fix(widget.path)).exists();
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() => _available = ok);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final missing = _available == false;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? Colors.white12 : cs.surface,
        borderRadius: BorderRadius.circular(10),
        boxShadow: isDark ? [] : AppShadows.soft,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            missing
                ? Icons.insert_drive_file_outlined
                : (widget.icon ?? Icons.insert_drive_file),
            size: 18,
            color: missing ? cs.error.withOpacity(0.8) : null,
          ),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 180),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.fileName,
                  overflow: TextOverflow.ellipsis,
                  style: missing
                      ? TextStyle(color: cs.onSurface.withOpacity(0.5))
                      : null,
                ),
                if (missing)
                  Text(
                    l10n?.attachmentUnavailable ?? 'Unavailable',
                    style: TextStyle(fontSize: 10.5, color: cs.error),
                  ),
              ],
            ),
          ),
          if (widget.warningTooltip != null &&
              widget.warningTooltip!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 2),
              child: Tooltip(
                message: widget.warningTooltip!,
                child: Icon(
                  Icons.warning_amber_rounded,
                  size: 15,
                  color: cs.error,
                ),
              ),
            ),
          const SizedBox(width: 6),
          widget.removeButton,
        ],
      ),
    );
  }
}
