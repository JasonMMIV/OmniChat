import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform, visibleForTesting;

import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../../../core/services/haptics.dart';

import 'package:flutter/scheduler.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import 'dart:io';

import 'package:open_filex/open_filex.dart';

import '../../../core/services/api/attachment_kind.dart';
import '../../../shared/widgets/audio_clip_player.dart';
import 'user_attachment_card.dart';
import 'generated_images_inline.dart';
import 'video_generation_card.dart';
import '../../../core/services/video/video_model_capabilities.dart';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

// import 'package:easy_image_viewer/easy_image_viewer.dart';
import 'dart:convert';

import 'package:characters/characters.dart';

import '../pages/image_viewer_page.dart';
import '../tools/tool_presentation.dart';
import '../../model/widgets/model_select_sheet.dart';
import '../../provider/pages/providers_page.dart';
import '../pages/html_preview_page.dart';
import '../../../utils/markdown_preview_html.dart';
import '../../../core/models/chat_message.dart';
import '../../../core/models/file_record.dart';
import '../../../icons/lucide_adapter.dart';
// import '../../../theme/design_tokens.dart';
import '../../../core/providers/user_provider.dart';
import '../../../core/services/api/tool_image_send_status.dart';
import '../../../core/services/chat/chat_service.dart';
import '../../../core/services/chat/ask_user_models.dart';
import '../../../core/services/chat/storage/message_part_codec.dart';
import '../../../core/services/chat/todo_models.dart';
import '../../../core/services/agent/approval.dart';
import '../../../core/services/agent/subagent.dart';
import '../../../core/services/agent/subagent_profiles.dart';
import '../../../core/services/workspace/workspace_resolver.dart';
import '../../../core/providers/assistant_provider.dart';

import 'package:intl/intl.dart';

import '../../../utils/sandbox_path_resolver.dart';
import '../../../utils/avatar_cache.dart';
import '../../../utils/assistant_regex.dart';
import '../../../core/models/assistant.dart';
import '../../../core/providers/tts_provider.dart';
import '../../../shared/widgets/markdown_with_highlight.dart';
import '../../../shared/markdown/markdown_render_policy.dart';
import '../../../shared/markdown/markdown_surface_scope.dart';
import '../../../shared/widgets/snackbar.dart';
import 'ai_team_proposals_section.dart';
import 'answer_review_card.dart';
import 'message_stats_line.dart';
import 'cowork_tool_cards.dart';
import 'tool_image_send_badge.dart';
import 'process_group_card.dart';
import 'process_group_logic.dart';

import 'package:url_launcher/url_launcher.dart';

import '../../../l10n/app_localizations.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/providers/model_provider.dart';
import '../../../core/models/assistant_regex.dart';
import '../../../shared/widgets/ios_tactile.dart';
import '../../../desktop/desktop_context_menu.dart';
import '../../../desktop/menu_anchor.dart';
import '../../../desktop/html_preview_dialog.dart';
import '../widgets/workspace_file_browser.dart';
import '../../provider/widgets/oauth_message_recovery.dart';
import '../../../shared/widgets/emoji_text.dart';

import 'package:markdown/markdown.dart' as md;
import 'package:super_clipboard/super_clipboard.dart';

final RegExp _urlSchemeRe = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*:');

Uri? _tryNormalizeExternalUri(String raw) {
  var u = raw.trim();
  if (u.isEmpty) return null;

  // Handle JSON-ish values like `"example.com"` defensively.
  if ((u.startsWith('"') && u.endsWith('"')) ||
      (u.startsWith("'") && u.endsWith("'"))) {
    u = u.substring(1, u.length - 1).trim();
    if (u.isEmpty) return null;
  }

  if (u.startsWith('//')) {
    u = 'https:$u';
  } else if (!_urlSchemeRe.hasMatch(u)) {
    u = 'https://$u';
  }

  return Uri.tryParse(u);
}

/// Muted card text color shared by the process rows (tool cards, reasoning
/// body, process-group header) — the AnyBuff "no accent color" rule: live
/// state is carried by wording + motion, not color.
Color cardTextColor(bool isDark) =>
    isDark ? const Color(0xFF9E9EA4) : const Color(0xFF7E7F83);

class ChatMessageWidget extends StatefulWidget {
  final ChatMessage message;
  final Widget? modelIcon;
  final bool showModelIcon;
  // Assistant identity override
  final bool useAssistantAvatar;
  final String? assistantName;
  final String? assistantAvatar; // path/url/emoji; null => use initial
  final bool showUserAvatar;
  final bool showTokenStats;
  final VoidCallback? onRegenerate;
  final VoidCallback? onResend;
  final VoidCallback? onCopy;
  final VoidCallback? onTranslate;
  final VoidCallback? onSpeak;
  final VoidCallback? onMore;
  final VoidCallback? onEdit; // user: edit
  final VoidCallback? onDelete; // user: delete
  // Optional version switcher (branch) UI controls
  final int? versionIndex; // zero-based
  final int? versionCount;
  final VoidCallback? onPrevVersion;
  final VoidCallback? onNextVersion;
  // Optional reasoning UI props (for reasoning-capable models)
  final String? reasoningText;
  final bool reasoningExpanded;
  final bool reasoningLoading;
  final DateTime? reasoningStartAt;
  final DateTime? reasoningFinishedAt;

  /// 過程收褶: the moment this message's process group ENDED (last thinking
  /// segment / tool call finished) — the header timer's freeze anchor, which
  /// is deliberately NOT [reasoningFinishedAt] (thinking pause). Null for
  /// messages persisted before 2026-10-05; the header then falls back to the
  /// thinking end.
  final DateTime? reasoningProcessFinishedAt;

  /// 過程收褶: when this message's process group STARTED — the first process
  /// event (first tool call OR first thinking token). Null for messages
  /// persisted before 2026-10-05; the header then falls back to
  /// [reasoningStartAt].
  final DateTime? reasoningProcessStartedAt;
  final VoidCallback? onToggleReasoning;
  // For multiple reasoning segments
  final List<ReasoningSegment>? reasoningSegments;
  // 過程收褶 (process folding): explicit fold pin for this message's process
  // group — null = follow the live verdict (B2), true/false = user-pinned
  // (wins over run state; B1 forced-open still bypasses it). See
  // process_group_logic.dart `resolveProcessOpen`.
  final bool? processGroupExplicitOpen;
  // 過程收褶 (process folding): the process-group header was tapped. The
  // widget reports the state it is currently RENDERING (open) plus the B1
  // forced-open verdict — the call site pins `!open` and ignores taps while
  // a user-action card holds the group open. Capturing the rendered state
  // (instead of recomputing it in the controller) guarantees the pin flips
  // exactly what the user saw, including the inline-<think> fallback path.
  final void Function(bool open, bool forcedOpen)? onToggleProcessGroup;
  // Optional translation UI props
  final bool translationExpanded;
  final VoidCallback? onToggleTranslation;
  // MCP tool calls/results mixed-in cards
  final List<ToolUIPart>? toolParts;

  /// Persisted `video_generation` part for assistant video turns.
  final VideoGenerationUIPart? videoPart;

  /// True for the user prompt paired with a video turn (copy/delete only).
  final bool isVideoUserMessage;
  final VoidCallback? onVideoCancel;
  final VoidCallback? onVideoRetryDownload;
  final VoidCallback? onVideoRegenerate;
  final VoidCallback? onVideoDelete;
  final VoidCallback? onVideoLoadPrompt;

  /// Id of the newest assistant message on the active branch that carries a
  /// `write_todos` part. Only that message's last plan card starts expanded
  /// (Phase 3-3); older plans stay folded.
  final String? latestTodoMessageId;

  /// Answer Review v1 card (persisted or live). The card renders inside the
  /// process group, after the thinking/tool rows.
  final AnswerReviewViewData? answerReview;

  /// True while the answer is still streaming (the card starts expanded).
  final bool answerReviewLive;
  // Hide streaming dots when pinned globally
  final bool hideStreamingIndicator;
  // P1-3: submit an ask_user answer (resumes generation)
  final void Function(
    String assistantMessageId,
    String toolCallId,
    Map<String, dynamic> answerPayload,
  )?
  onSubmitAskUserAnswer;
  // P1-1: resolve an approval-pending tool call (approve/deny, resumes)
  final Future<void> Function(
    String assistantMessageId,
    String toolCallId, {
    required bool approve,
  })?
  onResolveApproval;

  /// Writes a lazily loaded tool detail back into the in-memory timeline part
  /// so reopening the same card does not query SQLite again.
  final void Function(
    String assistantMessageId,
    String toolCallId,
    Map<String, dynamic> detail,
  )?
  onToolDetailLoaded;

  // Direct @profile delegation result card: Continue reuses the helper
  // session id for the next composer send.
  final void Function(String profileId, String sessionId)? onContinueSubagent;
  // `/skill` load rows (2026-10-06): names of the skills the user invoked via
  // `/skill <name>` in this turn's user message (derived by the message
  // list). Rendered as static 載入技能 rows above the process group — the
  // `/skill` counterpart of the autonomous `skill` tool card, which the
  // assembly-time injection never produces.
  final List<String> userInvokedSkillNames;

  /// Plan M4: renders the subscription re-login recovery card under the last
  /// assistant turn. The card itself is gated per message by
  /// `OAuthRecoveryRegistry` and is a no-op for API-key providers.
  final bool showOAuthRecovery;

  const ChatMessageWidget({
    super.key,
    required this.message,
    this.modelIcon,
    this.showModelIcon = true,
    this.useAssistantAvatar = false,
    this.assistantName,
    this.assistantAvatar,
    this.showUserAvatar = true,
    this.showTokenStats = true,
    this.onRegenerate,
    this.onResend,
    this.onCopy,
    this.onTranslate,
    this.onSpeak,
    this.onMore,
    this.onEdit,
    this.onDelete,
    this.versionIndex,
    this.versionCount,
    this.onPrevVersion,
    this.onNextVersion,
    this.reasoningText,
    this.reasoningExpanded = false,
    this.reasoningLoading = false,
    this.reasoningStartAt,
    this.reasoningFinishedAt,
    this.reasoningProcessFinishedAt,
    this.reasoningProcessStartedAt,
    this.onToggleReasoning,
    this.reasoningSegments,
    this.processGroupExplicitOpen,
    this.onToggleProcessGroup,
    this.translationExpanded = true,
    this.onToggleTranslation,
    this.toolParts,
    this.videoPart,
    this.isVideoUserMessage = false,
    this.onVideoCancel,
    this.onVideoRetryDownload,
    this.onVideoRegenerate,
    this.onVideoDelete,
    this.onVideoLoadPrompt,
    this.latestTodoMessageId,
    this.answerReview,
    this.answerReviewLive = false,
    this.hideStreamingIndicator = false,
    this.onSubmitAskUserAnswer,
    this.onResolveApproval,
    this.onToolDetailLoaded,
    this.onContinueSubagent,
    this.userInvokedSkillNames = const <String>[],
    this.showOAuthRecovery = false,
  });

  @override
  State<ChatMessageWidget> createState() => _ChatMessageWidgetState();
}

class _ChatMessageWidgetState extends State<ChatMessageWidget> {
  // Match vendor inline thinking blocks: <think>...</think> or <thought>...</thought> (or until end)
  static final RegExp THINKING_REGEX = RegExp(
    r"<(?:think|thought)>([\s\S]*?)(?:</(?:think|thought)>|$)",
    dotAll: true,
  );
  final DateFormat _dateFormat = DateFormat('yyyy-MM-dd HH:mm:ss');
  // Local expand state for inline <think> card (defaults to expanded)
  bool? _inlineThinkExpanded;
  bool _inlineThinkManuallyToggled = false;
  bool _inlineThinkWasLoading = false;
  // User message context menu state
  final GlobalKey _userBubbleKey = GlobalKey();
  OverlayEntry? _userMenuOverlay;
  bool _userMenuActive = false; // for bubble highlight/scale
  // Desktop anchored menus for bottom action buttons
  final GlobalKey _moreBtnKey1 = GlobalKey();
  final GlobalKey _translateBtnKey1 = GlobalKey();
  final GlobalKey _moreBtnKey2 = GlobalKey();
  final GlobalKey _translateBtnKey2 = GlobalKey();
  // Citations parsed from the persisted search tool results. The timeline
  // only holds summaries, so this is loaded on demand for the visible message.
  List<Map<String, dynamic>> _loadedSearchItems =
      const <Map<String, dynamic>>[];
  String? _searchItemsMessageId;
  bool _searchItemsLoading = false;

  String _reviewSummary(AppLocalizations l10n, AnswerReviewViewData data) {
    final report = data.report;
    final status = answerReviewStatusLabel(l10n, report.phase);
    final count = report.issues.length;
    return count > 0
        ? l10n.chatAnswerReviewGroupSummary(status, count)
        : status;
  }

  @override
  void initState() {
    super.initState();
    _loadSearchItemsIfNeeded();

    // Determine initial state for inline <think> card BEFORE first paint to avoid
    // post-frame size changes that can cause list scroll jitter/snapping.
    try {
      // Check whether this message is using inline <think> content
      final extracted = THINKING_REGEX
          .allMatches(widget.message.content)
          .map((m) => (m.group(1) ?? '').trim())
          .where((s) => s.isNotEmpty)
          .join('\n\n');
      final usingInlineThink =
          (widget.reasoningText == null || widget.reasoningText!.isEmpty) &&
          extracted.isNotEmpty;
      final loading =
          usingInlineThink &&
          widget.message.isStreaming &&
          !widget.message.content.contains('</think>');

      // Persist last loading state for later checks
      _inlineThinkWasLoading = loading;

      if (usingInlineThink && _inlineThinkExpanded == null) {
        final autoCollapse = context
            .read<SettingsProvider>()
            .autoCollapseThinking;
        // While loading we default to expanded; once finished honor auto-collapse.
        _inlineThinkExpanded = loading
            ? true
            : !autoCollapse
            ? true
            : false;
      }
    } catch (_) {
      // If anything fails here, fall back to later update logic.
    }
  }

  @override
  void didUpdateWidget(covariant ChatMessageWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.message.id != widget.message.id) {
      _loadedSearchItems = const <Map<String, dynamic>>[];
      _searchItemsMessageId = null;
      _searchItemsLoading = false;
    }
    _loadSearchItemsIfNeeded();
    // Auto-collapse when inline <think> transitions from loading -> finished
    _applyAutoCollapseInlineThinkIfFinished(oldWidget: oldWidget);
  }

  /// Loads the citation rows for restored search parts. Only search result
  /// rows are read; the rest of the message's tool bodies stay lazy.
  void _loadSearchItemsIfNeeded() {
    if (widget.message.role != 'assistant') return;
    final parts = widget.toolParts;
    if (parts == null || parts.isEmpty) return;
    final needsLoad = parts.any(
      (part) =>
          (part.toolName == 'search_web' ||
              part.toolName == 'builtin_search') &&
          !part.contentLoaded,
    );
    if (!needsLoad) return;
    if (_searchItemsLoading || _searchItemsMessageId == widget.message.id) {
      return;
    }
    _searchItemsLoading = true;
    _searchItemsMessageId = widget.message.id;
    final messageId = widget.message.id;
    Future<void>(() async {
      if (!mounted) return;
      try {
        final chat = context.read<ChatService>();
        final items = await chat.getSearchCitations(messageId);
        if (!mounted || widget.message.id != messageId) return;
        setState(() => _loadedSearchItems = items);
      } catch (_) {
      } finally {
        _searchItemsLoading = false;
      }
    });
  }

  void _applyAutoCollapseInlineThinkIfFinished({ChatMessageWidget? oldWidget}) {
    if (!mounted) return;
    // Determine if using inline <think>
    final newExtracted = THINKING_REGEX
        .allMatches(widget.message.content)
        .map((m) => (m.group(1) ?? '').trim())
        .where((s) => s.isNotEmpty)
        .join('\n\n');
    final usingInlineThinkNew =
        (widget.reasoningText == null || widget.reasoningText!.isEmpty) &&
        newExtracted.isNotEmpty;
    final loadingNew =
        usingInlineThinkNew &&
        widget.message.isStreaming &&
        !widget.message.content.contains('</think>');

    bool loadingOld = false;
    if (oldWidget != null) {
      final oldExtracted = THINKING_REGEX
          .allMatches(oldWidget.message.content)
          .map((m) => (m.group(1) ?? '').trim())
          .where((s) => s.isNotEmpty)
          .join('\n\n');
      final usingInlineThinkOld =
          (oldWidget.reasoningText == null ||
              oldWidget.reasoningText!.isEmpty) &&
          oldExtracted.isNotEmpty;
      loadingOld =
          usingInlineThinkOld &&
          oldWidget.message.isStreaming &&
          !oldWidget.message.content.contains('</think>');
    }

    // Persist last loading to assist other checks
    _inlineThinkWasLoading = loadingNew;

    final autoCollapse = context.read<SettingsProvider>().autoCollapseThinking;

    // If finished now (not loading), inline think is used, and auto-collapse is on
    // Only collapse when user hasn't manually toggled; also if we don't yet have a chosen state.
    final finishedNow = usingInlineThinkNew && !loadingNew;
    final justFinished = oldWidget != null
        ? (loadingOld && finishedNow)
        : finishedNow;

    if (autoCollapse && finishedNow && justFinished) {
      if (!_inlineThinkManuallyToggled || _inlineThinkExpanded == null) {
        if (mounted) setState(() => _inlineThinkExpanded = false);
        return;
      }
    }

    // On first mount where already finished and no user choice yet, honor autoCollapse
    if (oldWidget == null &&
        usingInlineThinkNew &&
        !loadingNew &&
        _inlineThinkExpanded == null) {
      if (autoCollapse) {
        if (mounted) setState(() => _inlineThinkExpanded = false);
      } else {
        if (mounted) setState(() => _inlineThinkExpanded = true);
      }
    }
  }

  Future<void> _copyFormattedText(String text) async {
    try {
      final html = md.markdownToHtml(
        text,
        extensionSet: md.ExtensionSet.gitHubFlavored,
      );
      final item = DataWriterItem();
      item.add(Formats.htmlText(html));
      item.add(Formats.plainText(text));
      await SystemClipboard.instance?.write([item]);
    } catch (e) {
      // Fallback to purely plain text if super_clipboard fails
      await Clipboard.setData(ClipboardData(text: text));
    }
  }

  String _assistantNameFallback() {
    try {
      final chat = context.read<ChatService>();
      final convo = chat.getConversation(widget.message.conversationId);
      final aId = convo?.assistantId;
      if (aId != null && aId.isNotEmpty) {
        final ap = context.read<AssistantProvider>();
        final a = ap.getById(aId);
        final name = a?.name.trim();
        if (name != null && name.isNotEmpty) return name;
      }
    } catch (_) {}
    return 'AI Assistant';
  }

  Assistant? _assistantForMessage() {
    try {
      final chat = context.read<ChatService>();
      final convo = chat.getConversation(widget.message.conversationId);
      final aId = convo?.assistantId;
      if (aId == null || aId.isEmpty) return null;
      final ap = context.watch<AssistantProvider>();
      return ap.getById(aId);
    } catch (_) {
      return null;
    }
  }

  String _resolveModelDisplayName(SettingsProvider settings) {
    final modelId = widget.message.modelId;
    if (modelId == null || modelId.trim().isEmpty) {
      // Prefer assistant's name when model id is missing (e.g., preset assistant messages)
      return _assistantNameFallback();
    }

    final providerId = widget.message.providerId;
    String baseId = modelId;
    if (providerId != null && providerId.isNotEmpty) {
      try {
        final cfg = settings.getProviderConfig(providerId);
        final ov = cfg.modelOverrides[modelId] as Map?;
        if (ov != null) {
          final name = (ov['name'] as String?)?.trim();
          if (name != null && name.isNotEmpty) {
            return name;
          }
          final apiId = (ov['apiModelId'] ?? ov['api_model_id'])
              ?.toString()
              .trim();
          if (apiId != null && apiId.isNotEmpty) {
            baseId = apiId;
          }
        }
      } catch (_) {
        // ignore lookup failures; fall through to inferred name.
      }
    }

    final inferred = ModelRegistry.infer(
      ModelInfo(id: baseId, displayName: baseId),
    );
    final fallback = inferred.displayName.trim();
    return fallback.isNotEmpty ? fallback : baseId;
  }

  @override
  void dispose() {
    try {
      _userMenuOverlay?.remove();
    } catch (_) {}
    _userMenuOverlay = null;
    super.dispose();
  }

  void _removeUserMenuOverlay() {
    try {
      _userMenuOverlay?.remove();
    } catch (_) {}
    _userMenuOverlay = null;
    if (mounted && _userMenuActive) setState(() => _userMenuActive = false);
  }

  void _showUserContextMenu() {
    // Haptic feedback (optional)
    try {
      Haptics.light();
    } catch (_) {}

    final box = _userBubbleKey.currentContext?.findRenderObject() as RenderBox?;
    final overlay = Overlay.of(context);
    final overlayBox = overlay?.context.findRenderObject() as RenderBox?;
    if (box == null || overlayBox == null || overlay == null) return;

    final bubbleTopLeft = box.localToGlobal(Offset.zero, ancestor: overlayBox);
    final bubbleSize = box.size;
    final screenSize = overlayBox.size;
    final insets = MediaQuery.paddingOf(context); // status bar / gesture insets
    final safeLeft = insets.left + 12;
    final safeRight = insets.right + 12;
    final safeTop = insets.top + 12;
    final safeBottom = insets.bottom + 12;

    const double menuWidth = 220; // compact width
    const double estMenuHeight = 140; // ~ 3 rows
    const double gap = 10; // space between bubble and menu

    // Horizontal placement: align menu's right edge to bubble's right edge,
    // and clamp into safe area for better reachability on long messages.
    final double bubbleRight = bubbleTopLeft.dx + bubbleSize.width;
    double x = bubbleRight - menuWidth;
    final double minX = safeLeft;
    final double maxX = screenSize.width - safeRight - menuWidth;
    if (x < minX) x = minX;
    if (x > maxX) x = maxX;

    // Decide above vs below using safe area
    final availableAbove = bubbleTopLeft.dy - gap - safeTop;
    final availableBelow =
        (screenSize.height - safeBottom) -
        (bubbleTopLeft.dy + bubbleSize.height + gap);
    final bool canPlaceAbove = availableAbove >= estMenuHeight;
    final bool canPlaceBelow = availableBelow >= estMenuHeight;

    bool placeAbove;
    if (canPlaceAbove) {
      placeAbove = true;
    } else if (canPlaceBelow) {
      placeAbove = false;
    } else {
      // Fallback: choose the side with more space
      placeAbove = availableAbove > availableBelow;
    }

    double y = placeAbove
        ? (bubbleTopLeft.dy - estMenuHeight - gap)
        : (bubbleTopLeft.dy + bubbleSize.height + gap);

    // Clamp vertically to remain fully visible within safe area
    final double minY = safeTop;
    final double maxY = screenSize.height - safeBottom - estMenuHeight;
    if (y < minY) y = minY;
    if (y > maxY) y = maxY;

    if (mounted) setState(() => _userMenuActive = true);
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context)!;

    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'context-menu',
      barrierColor: Colors.black.withOpacity(0.08),
      pageBuilder: (ctx, _, __) {
        return Stack(
          children: [
            // Positioned popup
            Positioned(
              left: x,
              top: y,
              width: menuWidth,
              child: _AnimatedPopup(
                child: DecoratedBox(
                  // Draw border outside the clipped/blurred content to avoid corner clipping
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
                        child: Material(
                          color: Colors.transparent,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _MenuItem(
                                icon: Lucide.Copy,
                                label: l10n.shareProviderSheetCopyButton,
                                onTap: () async {
                                  Navigator.of(ctx).pop();
                                  if (widget.onCopy != null) {
                                    widget.onCopy!.call();
                                  } else {
                                    await _copyFormattedText(
                                      widget.message.content,
                                    );
                                    if (mounted) {
                                      showAppSnackBar(
                                        context,
                                        message: l10n
                                            .chatMessageWidgetCopiedToClipboard,
                                        type: NotificationType.success,
                                      );
                                    }
                                  }
                                },
                              ),
                              _MenuItem(
                                icon: Lucide.Pencil,
                                label: l10n.messageMoreSheetEdit,
                                onTap: () {
                                  Navigator.of(ctx).pop();
                                  (widget.onEdit ?? widget.onMore)?.call();
                                },
                              ),
                              _MenuItem(
                                icon: Lucide.Trash2,
                                danger: true,
                                label: l10n.messageMoreSheetDelete,
                                onTap: () {
                                  Navigator.of(ctx).pop();
                                  (widget.onDelete ?? widget.onMore)?.call();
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
          ],
        );
      },
    ).whenComplete(() {
      if (mounted) setState(() => _userMenuActive = false);
    });
  }

  Widget _buildUserAvatar(UserProvider userProvider, ColorScheme cs) {
    Widget avatarContent;

    if (userProvider.avatarType == 'emoji' &&
        userProvider.avatarValue != null) {
      final bool isIOS = defaultTargetPlatform == TargetPlatform.iOS;
      final double fs = 18;
      final Offset? nudge = isIOS ? Offset(fs * 0.065, fs * -0.05) : null;
      avatarContent = Center(
        child: EmojiText(
          userProvider.avatarValue!,
          fontSize: fs,
          optimizeEmojiAlign: true,
          nudge: nudge,
        ),
      );
    } else if (userProvider.avatarType == 'url' &&
        userProvider.avatarValue != null) {
      final url = userProvider.avatarValue!;
      avatarContent = FutureBuilder<String?>(
        future: AvatarCache.getPath(url),
        builder: (ctx, snap) {
          final p = snap.data;
          if (p != null && File(p).existsSync()) {
            return ClipOval(
              child: Image.file(
                File(p),
                width: 32,
                height: 32,
                fit: BoxFit.cover,
              ),
            );
          }
          return ClipOval(
            child: Image.network(
              url,
              width: 32,
              height: 32,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) =>
                  Icon(Lucide.User, size: 18, color: cs.primary),
            ),
          );
        },
      );
    } else if (userProvider.avatarType == 'file' &&
        userProvider.avatarValue != null) {
      final fixed = SandboxPathResolver.fix(userProvider.avatarValue!);
      final f = File(fixed);
      if (f.existsSync()) {
        avatarContent = ClipOval(
          child: Image.file(f, width: 32, height: 32, fit: BoxFit.cover),
        );
      } else {
        avatarContent = Icon(Lucide.User, size: 18, color: cs.primary);
      }
    } else {
      avatarContent = Icon(Lucide.User, size: 18, color: cs.primary);
    }

    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: cs.primary.withOpacity(0.1),
        shape: BoxShape.circle,
      ),
      child: avatarContent,
    );
  }

  Widget _buildToolMessage() {
    // Parse JSON payload embedded in tool message content
    String toolName = 'tool';
    Map<String, dynamic> args = const {};
    String result = '';
    try {
      final obj = jsonDecode(widget.message.content) as Map<String, dynamic>;
      toolName = (obj['tool'] ?? 'tool').toString();
      final a = obj['arguments'];
      if (a is Map<String, dynamic>) args = a;
      result = (obj['result'] ?? '').toString();
    } catch (_) {}

    final part = ToolUIPart(
      id: widget.message.id,
      toolName: toolName,
      arguments: args,
      content: result,
      loading: false,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: _ToolCallItem(
        part: part,
        assistantMessageId: widget.message.id,
        modelId: widget.message.modelId,
        providerId: widget.message.providerId,
        // Legacy single-card row: the only plan card in this message.
        isLatestPlan: true,
        onSubmitAskUserAnswer: widget.onSubmitAskUserAnswer,
        onResolveApproval: widget.onResolveApproval,
        onToolDetailLoaded: widget.onToolDetailLoaded,
        onRegenerate: widget.onRegenerate,
      ),
    );
  }

  Widget _buildUserMessage() {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final userProvider = context.watch<UserProvider>();
    final l10n = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsProvider>();
    final parsed = _parseUserContent(widget.message.content);
    final assistant = _assistantForMessage();
    final visualText = applyAssistantRegexes(
      parsed.text,
      assistant: assistant,
      scope: AssistantRegexScope.user,
      visual: true,
    );
    final showUserActions = settings.showUserMessageActions;
    final showVersionSwitcher =
        !widget.isVideoUserMessage && (widget.versionCount ?? 1) > 1;
    final bool isDesktop =
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // Header: User info and avatar
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (settings.showUserNameTimestamp || widget.showTokenStats)
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (settings.showUserNameTimestamp)
                        Text(
                          userProvider.name,
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: cs.onSurface.withOpacity(0.7),
                          ),
                        ),
                      Builder(
                        builder: (context) {
                          final List<Widget> wrapChildren = [];
                          if (settings.showUserNameTimestamp) {
                            wrapChildren.add(
                              Text(
                                _dateFormat.format(widget.message.timestamp),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: cs.onSurface.withOpacity(0.5),
                                ),
                              ),
                            );
                          }
                          if (widget.showTokenStats) {
                            wrapChildren.add(
                              MessageStatsLine(message: widget.message),
                            );
                          }
                          return wrapChildren.isNotEmpty
                              ? Wrap(
                                  alignment: WrapAlignment.end,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  runSpacing: 2,
                                  children: wrapChildren,
                                )
                              : const SizedBox.shrink();
                        },
                      ),
                    ],
                  ),
                ),
              if (widget.showUserAvatar) ...[
                const SizedBox(width: 8),
                // User avatar
                _buildUserAvatar(userProvider, cs),
              ],
            ],
          ),
          const SizedBox(height: 8),
          // Message content (context menu: long-press on mobile, right-click on desktop)
          GestureDetector(
            onLongPressStart: isDesktop ? null : (_) => _showUserContextMenu(),
            onSecondaryTapDown: isDesktop
                ? (details) => _showUserContextMenuAt(details.globalPosition)
                : null,
            behavior: HitTestBehavior.translucent,
            child: Container(
              key: _userBubbleKey,
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * 0.75,
              ),
              child: _buildBubbleContainer(
                context: context,
                isUser: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (visualText.isNotEmpty)
                      Builder(
                        builder: (context) {
                          final double baseUser = isDesktop ? 14.0 : 15.5;

                          Widget content;
                          if (settings.enableUserMarkdown) {
                            content = DefaultTextStyle.merge(
                              style: TextStyle(
                                fontSize: baseUser,
                                height: 1.45,
                              ),
                              child: MarkdownWithCodeHighlight(
                                text: visualText,
                                baseStyle: TextStyle(
                                  fontSize: baseUser,
                                  height: 1.45,
                                ),
                                renderPolicy: MarkdownRenderPolicy.standard,
                              ),
                            );
                          } else {
                            content = Text(
                              visualText,
                              style: TextStyle(
                                fontSize: baseUser, // slightly smaller on desktop for readability
                                height: 1.4,
                                color: cs.onSurface,
                              ),
                            );
                          }

                          // Enable desktop selection/copy for user messages (bypassed on Windows to prevent flutter_windows.dll 0xc0000005 crashes)
                          return isDesktop
                              ? SelectionArea(
                                  key: ValueKey('user_${widget.message.id}'),
                                  child: content,
                                )
                              : content;
                        },
                      ),
                    if (parsed.images.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Builder(
                        builder: (context) {
                          final imgs = parsed.images;
                          return Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: imgs.asMap().entries.map((entry) {
                              final idx = entry.key;
                              final p = entry.value;
                              return Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: () {
                                    Navigator.of(context).push(
                                      PageRouteBuilder(
                                        pageBuilder: (_, __, ___) =>
                                            ImageViewerPage(
                                              images: imgs,
                                              initialIndex: idx,
                                            ),
                                        transitionDuration: const Duration(
                                          milliseconds: 360,
                                        ),
                                        reverseTransitionDuration:
                                            const Duration(milliseconds: 280),
                                        transitionsBuilder:
                                            (context, anim, sec, child) {
                                              final curved = CurvedAnimation(
                                                parent: anim,
                                                curve: Curves.easeOutCubic,
                                                reverseCurve:
                                                    Curves.easeInCubic,
                                              );
                                              return FadeTransition(
                                                opacity: curved,
                                                child: SlideTransition(
                                                  position: Tween<Offset>(
                                                    begin: const Offset(
                                                      0,
                                                      0.02,
                                                    ), // subtle upward drift
                                                    end: Offset.zero,
                                                  ).animate(curved),
                                                  child: child,
                                                ),
                                              );
                                            },
                                      ),
                                    );
                                  },
                                  borderRadius: BorderRadius.circular(8),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Hero(
                                      tag: 'img:$p',
                                      child: Image.file(
                                        File(SandboxPathResolver.fix(p)),
                                        width: 96,
                                        height: 96,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => Container(
                                          width: 96,
                                          height: 96,
                                          color: Colors.black12,
                                          child: const Icon(Icons.broken_image),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          );
                        },
                      ),
                    ],
                    if (parsed.docs.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: parsed.docs.map((d) {
                          // Audio gets an inline player; everything else keeps a
                          // document card that can show an unavailable state.
                          if (attachmentKindFor(d.mime, d.fileName) ==
                              AttachmentKind.audio) {
                            return AudioClipPlayer(
                              path: d.path,
                              fileName: d.fileName,
                            );
                          }
                          return UserAttachmentCard(
                            path: d.path,
                            fileName: d.fileName,
                            mime: d.mime,
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (showUserActions || showVersionSwitcher) ...[
            SizedBox(height: showUserActions ? 8 : 6),
            Align(
              alignment: Alignment.centerRight,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * 0.75,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (showUserActions) ...[
                      SizedBox(
                        width: 28,
                        height: 28,
                        child: Center(
                          child: IosIconButton(
                            size: 16,
                            padding: EdgeInsets.all(4),
                            icon: Lucide.Copy,
                            color: cs.onSurface.withOpacity(0.9),
                            onTap:
                                widget.onCopy ??
                                () async {
                                  await _copyFormattedText(
                                    widget.isVideoUserMessage
                                        ? parsed.text
                                        : widget.message.content,
                                  );
                                  if (mounted) {
                                    showAppSnackBar(
                                      context,
                                      message: l10n
                                          .chatMessageWidgetCopiedToClipboard,
                                      type: NotificationType.success,
                                    );
                                  }
                                },
                          ),
                        ),
                      ),
                      if (widget.isVideoUserMessage &&
                          widget.onDelete != null) ...[
                        const SizedBox(width: 6),
                        SizedBox(
                          width: 28,
                          height: 28,
                          child: Center(
                            child: IosIconButton(
                              size: 16,
                              padding: EdgeInsets.all(4),
                              icon: Lucide.Trash2,
                              color: cs.onSurface.withOpacity(0.9),
                              onTap: widget.onDelete,
                            ),
                          ),
                        ),
                      ],
                      if (!widget.isVideoUserMessage) ...[
                        const SizedBox(width: 6),
                        SizedBox(
                          width: 28,
                          height: 28,
                          child: Center(
                            child: IosIconButton(
                              size: 16,
                              padding: EdgeInsets.all(4),
                              icon: Lucide.RefreshCw,
                              color: cs.onSurface.withOpacity(0.9),
                              onTap: widget.onResend,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(width: 6),
                      if (widget.onEdit != null) ...[
                        SizedBox(
                          width: 28,
                          height: 28,
                          child: Center(
                            child: IosIconButton(
                              size: 16,
                              padding: EdgeInsets.all(4),
                              icon: Lucide.Pencil,
                              color: cs.onSurface.withOpacity(0.9),
                              onTap: widget.onEdit,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      if (!widget.isVideoUserMessage)
                        SizedBox(
                          width: 28,
                          height: 28,
                          child: Center(
                            child: GestureDetector(
                              key: _moreBtnKey1,
                              onTapDown: (d) {
                                final isDesktop =
                                    defaultTargetPlatform ==
                                        TargetPlatform.macOS ||
                                    defaultTargetPlatform ==
                                        TargetPlatform.windows ||
                                    defaultTargetPlatform ==
                                        TargetPlatform.linux;
                                if (isDesktop) {
                                  try {
                                    DesktopMenuAnchor.setPosition(
                                      d.globalPosition,
                                    );
                                  } catch (_) {}
                                }
                              },
                              onTap: () {
                                final isDesktop =
                                    defaultTargetPlatform ==
                                        TargetPlatform.macOS ||
                                    defaultTargetPlatform ==
                                        TargetPlatform.windows ||
                                    defaultTargetPlatform ==
                                        TargetPlatform.linux;
                                if (isDesktop) {
                                  _setAnchorFromKey(_moreBtnKey1);
                                }
                                widget.onMore?.call();
                              },
                              child: IosIconButton(
                                size: 16,
                                padding: EdgeInsets.all(4),
                                icon: Lucide.Ellipsis,
                                color: cs.onSurface.withOpacity(0.9),
                                onTap: null,
                              ),
                            ),
                          ),
                        ),
                    ],
                    if (showVersionSwitcher) ...[
                      if (showUserActions) const SizedBox(width: 6),
                      _BranchSelector(
                        index: widget.versionIndex ?? 0,
                        total: widget.versionCount ?? 1,
                        onPrev: widget.onPrevVersion,
                        onNext: widget.onNextVersion,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _showUserContextMenuAt(Offset globalPosition) async {
    final l10n = AppLocalizations.of(context)!;
    // Haptic feedback
    try {
      Haptics.light();
    } catch (_) {}
    await showDesktopContextMenuAt(
      context,
      globalPosition: globalPosition,
      items: [
        DesktopContextMenuItem(
          icon: Lucide.Copy,
          label: l10n.shareProviderSheetCopyButton,
          onTap: () async {
            if (widget.onCopy != null) {
              widget.onCopy!.call();
            } else {
              await _copyFormattedText(
                widget.isVideoUserMessage && widget.message.role == 'user'
                    ? _parseUserContent(widget.message.content).text
                    : widget.message.content,
              );
              if (mounted) {
                showAppSnackBar(
                  context,
                  message: l10n.chatMessageWidgetCopiedToClipboard,
                  type: NotificationType.success,
                );
              }
            }
          },
        ),
        if (!widget.isVideoUserMessage)
          DesktopContextMenuItem(
            icon: Lucide.Pencil,
            label: l10n.messageMoreSheetEdit,
            onTap: () => (widget.onEdit ?? widget.onMore)?.call(),
          ),
        DesktopContextMenuItem(
          icon: Lucide.Trash2,
          label: l10n.messageMoreSheetDelete,
          danger: true,
          onTap: () => (widget.onDelete ?? widget.onMore)?.call(),
        ),
      ],
    );
  }

  void _setAnchorFromKey(GlobalKey key) {
    final rb = key.currentContext?.findRenderObject() as RenderBox?;
    if (rb == null) return;
    try {
      final center = rb.localToGlobal(
        Offset(rb.size.width / 2, rb.size.height),
      );
      DesktopMenuAnchor.setPosition(center);
    } catch (_) {}
  }

  Widget _buildBubbleContainer({
    required BuildContext context,
    required bool isUser,
    required Widget child,
  }) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final settings = context.watch<SettingsProvider>();
    final style = settings.chatMessageBackgroundStyle;
    // P0 contrast: tell Markdown how it is painted (solid bubble, frosted, or
    // bare over a chat wallpaper) so body ink stays legible. Solid/default user
    // bubbles keep the plain theme ink; only translucent/bare cases get the
    // subtle text shadow (plan §3.10).
    final checkAssistantWallpaper =
        !isUser && style == ChatMessageBackgroundStyle.defaultStyle;
    String assistantBackground = '';
    if (checkAssistantWallpaper) {
      try {
        // Match the wallpaper actually painted by
        // HomePage._buildChatBackground, which uses currentAssistant.
        assistantBackground =
            (context.watch<AssistantProvider>().currentAssistant?.background ??
                    '')
                .trim();
      } catch (_) {
        assistantBackground = '';
      }
    }
    final isBareOverWallpaper =
        checkAssistantWallpaper && assistantBackground.isNotEmpty;
    final mdSurface = MarkdownSurface(
      surface: cs.surface,
      onSurface: cs.onSurface,
      onSurfaceVariant: cs.onSurfaceVariant,
      isTranslucent:
          style == ChatMessageBackgroundStyle.frosted || isBareOverWallpaper,
      hasWallpaper: isBareOverWallpaper,
    );
    final scopedChild = MarkdownSurfaceScope(surface: mdSurface, child: child);
    final wallpaperScrim = isBareOverWallpaper
        ? assistantWallpaperScrimColor(
            cs,
            maskStrength: settings.chatBackgroundMaskStrength,
          )
        : null;
    BorderRadius radius = BorderRadius.circular(16);
    switch (style) {
      case ChatMessageBackgroundStyle.frosted:
        return ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF1C1C1E).withOpacity(0.66)
                    : Colors.white.withOpacity(0.66),
                borderRadius: radius,
                border: Border.all(
                  color: cs.outlineVariant.withOpacity(0.14),
                  width: 0.8,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: scopedChild,
              ),
            ),
          ),
        );
      case ChatMessageBackgroundStyle.solid:
        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
            borderRadius: radius,
            border: Border.all(
              color: cs.outlineVariant.withOpacity(0.16),
              width: 0.8,
            ),
          ),
          padding: const EdgeInsets.all(12),
          child: scopedChild,
        );
      case ChatMessageBackgroundStyle.defaultStyle:
      default:
        // Default: keep original visual — user has a tinted bubble; assistant is bare
        if (isUser) {
          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark
                  ? cs.primary.withOpacity(0.15)
                  : cs.primary.withOpacity(0.08),
              borderRadius: radius,
            ),
            child: scopedChild,
          );
        }
        if (wallpaperScrim != null) {
          return Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(
              color: wallpaperScrim,
              borderRadius: radius,
            ),
            child: scopedChild,
          );
        }
        return scopedChild;
    }
  }

  Widget _buildAssistantBubbleContainer({
    required BuildContext context,
    required Widget child,
  }) {
    // Reuse same styles, but flag as non-user for default fallthrough
    return _buildBubbleContainer(context: context, isUser: false, child: child);
  }

  List<FileRecord> _messageFileRecords() {
    return context.watch<ChatService>().getMessageFileRecords(
      widget.message.id,
    );
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _showFileInFolder(FileRecord record) async {
    final l10n = AppLocalizations.of(context)!;
    final file = File(record.path);
    if (!await file.exists()) {
      if (mounted) {
        showAppSnackBar(
          context,
          message: l10n.chatMessageWidgetFileNotFound(record.fileName),
          type: NotificationType.error,
        );
      }
      return;
    }
    if (Platform.isWindows) {
      await Process.run('explorer', [
        '/select,',
        record.path.replaceAll('/', '\\'),
      ]);
      return;
    }
    if (Platform.isMacOS) {
      await Process.run('open', ['-R', record.path]);
      return;
    }
    if (Platform.isLinux) {
      await Process.run('xdg-open', [file.parent.path]);
      return;
    }

    final chatService = context.read<ChatService>();
    final conversation = chatService.getConversation(
      widget.message.conversationId,
    );
    final assistantProvider = context.read<AssistantProvider>();
    final assistant = conversation?.assistantId == null
        ? assistantProvider.currentAssistant
        : assistantProvider.getById(conversation!.assistantId!);
    final workspace = conversation == null
        ? null
        : (await WorkspaceResolver.resolve(
            conversation: conversation,
            project: assistant,
            conversationConfig: chatService.getConversationWorkspaceConfig(
              conversation.id,
            ),
            defaultConfig: context
                .read<SettingsProvider>()
                .defaultWorkspaceConfig,
          )).path;
    if (workspace == null || workspace.trim().isEmpty) return;
    if (!mounted) return;
    final relativeDirectory = p.relative(file.parent.path, from: workspace);
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => WorkspaceFileBrowser(
          workspacePath: workspace,
          initialRelativePath: relativeDirectory == '.'
              ? ''
              : relativeDirectory,
        ),
      ),
    );
  }

  Future<void> _openFileExternally(FileRecord record) async {
    final l10n = AppLocalizations.of(context)!;
    final result = await OpenFilex.open(record.path);
    if (!mounted || result.type == ResultType.done) return;
    showAppSnackBar(
      context,
      message: l10n.chatMessageWidgetCannotOpenFile(result.message),
      type: NotificationType.error,
    );
  }

  Future<void> _downloadFile(FileRecord record) async {
    final l10n = AppLocalizations.of(context)!;
    final file = File(record.path);
    if (!await file.exists()) {
      if (mounted) {
        showAppSnackBar(
          context,
          message: l10n.chatMessageWidgetFileNotFound(record.fileName),
          type: NotificationType.error,
        );
      }
      return;
    }
    try {
      if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
        final savePath = await FilePicker.platform.saveFile(
          dialogTitle: l10n.backupPageExportToFile,
          fileName: record.fileName,
        );
        if (savePath == null) return;
        await File(savePath).parent.create(recursive: true);
        await file.copy(savePath);
      } else {
        await Share.shareXFiles([XFile(record.path)], text: record.fileName);
      }
      if (mounted) {
        showAppSnackBar(
          context,
          message: l10n.messageExportSheetExportedAs(record.fileName),
          type: NotificationType.success,
        );
      }
    } catch (e) {
      if (mounted) {
        showAppSnackBar(
          context,
          message: l10n.messageExportSheetExportFailed('$e'),
          type: NotificationType.error,
        );
      }
    }
  }

  Future<void> _showFileActions(FileRecord record) async {
    final l10n = AppLocalizations.of(context)!;
    final isDesktop =
        Platform.isWindows || Platform.isLinux || Platform.isMacOS;
    final items = <DesktopContextMenuItem>[
      DesktopContextMenuItem(
        icon: Lucide.FolderOpen,
        label: l10n.chatMessageWidgetShowInFolder,
        onTap: () => _showFileInFolder(record),
      ),
      DesktopContextMenuItem(
        icon: Lucide.ExternalLink,
        label: l10n.chatMessageWidgetOpenExternally,
        onTap: () => _openFileExternally(record),
      ),
      DesktopContextMenuItem(
        icon: Lucide.Download,
        label: l10n.chatMessageWidgetDownload,
        onTap: () => _downloadFile(record),
      ),
    ];
    if (isDesktop) {
      await showDesktopContextMenuAt(
        context,
        globalPosition: DesktopMenuAnchor.positionOrCenter(context),
        items: items,
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final item in items)
              ListTile(
                leading: item.icon == null ? null : Icon(item.icon),
                title: Text(item.label),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  item.onTap?.call();
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _previewFile(FileRecord record) async {
    final l10n = AppLocalizations.of(context)!;
    final fixed = SandboxPathResolver.fix(record.path);
    final file = File(fixed);
    if (!await file.exists()) {
      if (mounted) {
        showAppSnackBar(
          context,
          message: l10n.chatMessageWidgetFileNotFound(record.fileName),
          type: NotificationType.error,
        );
      }
      return;
    }
    final ext = _fileExtension(record.fileName);
    if (_previewableImageExts.contains(ext)) {
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ImageViewerPage(images: [fixed], initialIndex: 0),
        ),
      );
      return;
    }
    if (_previewableTextExts.contains(ext)) {
      try {
        final length = await file.length();
        if (length > _previewMaxTextBytes) {
          await _openFileExternally(record);
          return;
        }
        final content = await file.readAsString();
        if (!mounted) return;
        await _pushTextPreview(content, ext);
        return;
      } catch (_) {
        // Reading as text failed (e.g. binary or encoding); fall back to the
        // system default app so the user can still open the file.
        if (!mounted) return;
        await _openFileExternally(record);
        return;
      }
    }
    await _openFileExternally(record);
  }

  Future<void> _pushTextPreview(String content, String ext) async {
    String html;
    var isXml = false;
    if (ext == 'md' || ext == 'markdown') {
      html = await MarkdownPreviewHtmlBuilder.buildFromMarkdown(
        context,
        content,
      );
    } else if (ext == 'xml' || ext == 'svg') {
      html = content;
      isXml = true;
    } else if (ext == 'html' || ext == 'htm') {
      html = content;
    } else {
      html =
          '<pre style="white-space: pre-wrap; word-break: break-word;">'
          '${_escapeHtml(content)}</pre>';
    }
    if (!mounted) return;
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      await showHtmlPreviewDesktopDialog(
        context,
        html: html,
        isXml: isXml,
        isMarkdown: ext == 'md' || ext == 'markdown',
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HtmlPreviewPage(
          html: html,
          isXml: isXml,
          isMarkdown: ext == 'md' || ext == 'markdown',
        ),
      ),
    );
  }

  static const Set<String> _previewableImageExts = {
    'png',
    'jpg',
    'jpeg',
    'gif',
    'webp',
    'bmp',
  };

  static const Set<String> _previewableTextExts = {
    'md',
    'markdown',
    'txt',
    'text',
    'json',
    'csv',
    'tsv',
    'html',
    'htm',
    'xml',
    'svg',
    'yaml',
    'yml',
    'log',
    'ini',
    'conf',
    'cfg',
    'toml',
    'css',
    'js',
    'jsx',
    'ts',
    'tsx',
    'py',
    'dart',
    'java',
    'c',
    'cpp',
    'h',
    'hpp',
    'go',
    'rs',
    'sh',
    'bat',
    'ps1',
    'sql',
    'php',
    'rb',
    'kt',
    'swift',
  };

  static const int _previewMaxTextBytes = 2 * 1024 * 1024;

  String _fileExtension(String fileName) {
    final dot = fileName.lastIndexOf('.');
    if (dot <= 0 || dot == fileName.length - 1) return '';
    return fileName.substring(dot + 1).toLowerCase();
  }

  String _escapeHtml(String input) {
    return input
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#39;');
  }

  Widget _buildFileCardsSection(List<FileRecord> records) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: records.map((record) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: IosCardPress(
              borderRadius: BorderRadius.circular(12),
              baseColor: cs.primaryContainer.withOpacity(0.24),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              onTap: () => _previewFile(record),
              child: Row(
                children: [
                  Icon(Lucide.FileText, size: 20, color: cs.primary),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          record.fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _formatFileSize(record.sizeBytes),
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurface.withOpacity(0.6),
                          ),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (d) {
                      if (Platform.isWindows ||
                          Platform.isLinux ||
                          Platform.isMacOS) {
                        DesktopMenuAnchor.setPosition(d.globalPosition);
                      }
                    },
                    onTap: () => _showFileActions(record),
                    child: IosIconButton(
                      size: 18,
                      padding: const EdgeInsets.all(4),
                      minSize: 32,
                      icon: Lucide.MoreVertical,
                      color: cs.onSurface.withOpacity(0.55),
                      semanticLabel: AppLocalizations.of(context)!
                          .chatMessageWidgetFileActions,
                      onTap: null,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  _ParsedUserContent _parseUserContent(String raw) {
    final imgRe = RegExp(r"\[image:(.+?)\]");
    final fileRe = RegExp(r"\[file:(.+?)\|(.+?)\|(.+?)\]");
    final images = <String>[];
    final docs = <_DocRef>[];
    final buffer = StringBuffer();
    int idx = 0;
    while (idx < raw.length) {
      final m1 = imgRe.matchAsPrefix(raw, idx);
      final m2 = fileRe.matchAsPrefix(raw, idx);
      if (m1 != null) {
        final p = m1.group(1)?.trim();
        if (p != null && p.isNotEmpty) images.add(p);
        idx = m1.end;
        continue;
      }
      if (m2 != null) {
        final path = m2.group(1)?.trim() ?? '';
        final name = m2.group(2)?.trim() ?? 'file';
        final mime = m2.group(3)?.trim() ?? 'text/plain';
        docs.add(_DocRef(path: path, fileName: name, mime: mime));
        idx = m2.end;
        continue;
      }
      buffer.write(raw[idx]);
      idx++;
    }
    return _ParsedUserContent(buffer.toString().trim(), images, docs);
  }

  Widget _buildAssistantMessage() {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsProvider>();
    final assistant = _assistantForMessage();

    // Extract vendor inline <think>...</think> content (if present)
    final extractedThinking = THINKING_REGEX
        .allMatches(widget.message.content)
        .map((m) => (m.group(1) ?? '').trim())
        .where((s) => s.isNotEmpty)
        .join('\n\n');
    // Remove all <think> blocks from the visible assistant content
    final contentWithoutThink = extractedThinking.isNotEmpty
        ? widget.message.content.replaceAll(THINKING_REGEX, '').trim()
        : widget.message.content;
    final visualContent = applyAssistantRegexes(
      contentWithoutThink,
      assistant: assistant,
      scope: AssistantRegexScope.assistant,
      visual: true,
    );

    // `generate_image` results belong to the assistant's answer, not to the
    // (often folded) process group. Rendering them in the bubble keeps the
    // image visible as soon as the tool finishes, even when tool cards are off.
    final generatedImages = _generatedImagePaths(widget.toolParts);
    final visualTranslation = widget.message.translation != null
        ? applyAssistantRegexes(
            widget.message.translation!,
            assistant: assistant,
            scope: AssistantRegexScope.assistant,
            visual: true,
          )
        : null;
    final translationText = visualTranslation ?? widget.message.translation;
    final bool hasTranslation =
        (translationText != null && translationText.isNotEmpty);
    final bool isTranslating =
        translationText == l10n.chatMessageWidgetTranslating;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Model info and time
          Row(
            children: [
              if (widget.useAssistantAvatar) ...[
                _buildAssistantAvatar(cs),
                const SizedBox(width: 8),
              ] else if (widget.showModelIcon) ...[
                widget.modelIcon ??
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: cs.secondary.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Lucide.Bot, size: 18, color: cs.secondary),
                    ),
                const SizedBox(width: 8),
              ],
              if (settings.showModelNameTimestamp || widget.showTokenStats)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (settings.showModelNameTimestamp)
                        Text(
                          widget.useAssistantAvatar
                              ? (widget.assistantName?.trim().isNotEmpty == true
                                    ? widget.assistantName!.trim()
                                    : 'Assistant')
                              : _resolveModelDisplayName(settings),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: cs.onSurface.withOpacity(0.7),
                          ),
                        ),
                      Builder(
                        builder: (context) {
                          final List<Widget> wrapChildren = [];
                          if (settings.showModelNameTimestamp) {
                            wrapChildren.add(
                              Text(
                                _dateFormat.format(widget.message.timestamp),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: cs.onSurface.withOpacity(0.5),
                                ),
                              ),
                            );
                          }
                          if (widget.showTokenStats) {
                            wrapChildren.add(
                              MessageStatsLine(message: widget.message),
                            );
                          }
                          return wrapChildren.isNotEmpty
                              ? Wrap(
                                  alignment: WrapAlignment.start,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  runSpacing: 2,
                                  children: wrapChildren,
                                )
                              : const SizedBox.shrink();
                        },
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          // AI Team proposals section (collapsible, "最終回答") — shown BEFORE reasoning
          if (widget.message.aiTeamProposalsJson != null &&
              widget.message.aiTeamProposalsJson!.isNotEmpty) ...[
            AiTeamProposalsSection(
              data: widget.message.aiTeamProposalsJson!,
              isStreaming: widget.message.isStreaming,
            ),
            const SizedBox(height: 4),
          ],
          // `/skill` load rows — the user-invoked counterpart of the `skill`
          // tool card: the `/skill` path resolves at message assembly (no
          // tool event exists), so without this the process area would show
          // nothing at all. One static row per invoked skill, gated by the
          // same display setting as tool cards.
          if (widget.userInvokedSkillNames.isNotEmpty && settings.showToolCards)
            for (final skillName in widget.userInvokedSkillNames)
              _UserSkillLoadRow(skillName: skillName),
          // 過程收褶 (process folding, PLAN_PROCESS_FOLDING.md Phase 3): the
          // mixed reasoning-segments path and the legacy fallback path (plain
          // reasoningText / inline <think> blocks, old conversations) both fold
          // into ONE process group per assistant message — header 處理中.../
          // Working… → 已完成/Worked, explicit pin, B1 forced-open.
          ...() {
            final bool isStreaming = widget.message.isStreaming;
            final tools = widget.toolParts ?? const <ToolUIPart>[];
            final bool hasAnswerText = visualContent.trim().isNotEmpty;
            final AnswerReviewViewData? answerReview = widget.answerReview;

            final List<ProcessThought> thoughts;
            if (widget.reasoningSegments != null &&
                widget.reasoningSegments!.isNotEmpty) {
              thoughts = widget.reasoningSegments!
                  .map(
                    (seg) => ProcessThought(
                      text: seg.text,
                      // Segment “loading” is the call-site contract:
                      // finishedAt == null && text non-empty.
                      loading: seg.loading,
                      toolStartIndex: seg.toolStartIndex,
                      // Card passthrough — thinking rows keep the original
                      // reasoning-card presentation and fold with the group
                      // (2026-10-05 revision). No per-card timer: the group
                      // header owns the one elapsed timer.
                      expanded: seg.expanded,
                      onToggle: seg.onToggle,
                    ),
                  )
                  .toList();
            } else {
              // Fallback path: legacy reasoningText or inline <think> blocks.
              final effectiveReasoningText =
                  (widget.reasoningText != null &&
                      widget.reasoningText!.isNotEmpty)
                  ? widget.reasoningText!
                  : extractedThinking;
              if (effectiveReasoningText.isNotEmpty) {
                final bool inlineThink =
                    (widget.reasoningText == null ||
                    widget.reasoningText!.isEmpty);
                final bool streamingThought = inlineThink
                    ? (isStreaming &&
                          !widget.message.content.contains('</think>'))
                    : widget.reasoningLoading;
                thoughts = [
                  ProcessThought(
                    text: effectiveReasoningText,
                    loading: streamingThought,
                    expanded: inlineThink
                        ? (_inlineThinkExpanded ?? true)
                        : widget.reasoningExpanded,
                    onToggle: inlineThink
                        ? () => setState(() {
                            _inlineThinkExpanded =
                                !(_inlineThinkExpanded ?? true);
                            _inlineThinkManuallyToggled = true;
                          })
                        : widget.onToggleReasoning,
                  ),
                ];
              } else {
                thoughts = const <ProcessThought>[];
              }
            }

            final model = buildProcessGroup(
              thoughts: thoughts,
              tools: <ProcessTool>[
                for (int i = 0; i < tools.length; i++)
                  ProcessTool(
                    index: i,
                    toolName: tools[i].toolName,
                    loading: tools[i].loading,
                    requiresUserAction: toolRequiresUserAction(
                      toolName: tools[i].toolName,
                      content: tools[i].content,
                    ),
                    keepOpen: tools[i].toolName == delegateSubagentToolName,
                  ),
              ],
              isStreaming: isStreaming,
              hasAnswerText: hasAnswerText,
              showThinkingCards: settings.showThinkingCards,
              showToolCards: settings.showToolCards,
              hasAnswerReview: answerReview != null,
              answerReviewLive: widget.answerReviewLive,
            );
            if (!model.visible) {
              // B3: no surviving rows — old layout reserved spacing for the
              // AI Team block even without reasoning/tool rows.
              if (widget.message.aiTeamProposalsJson != null &&
                  widget.message.aiTeamProposalsJson!.isNotEmpty) {
                return <Widget>[const SizedBox(height: 10)];
              }
              return const <Widget>[];
            }

            // AnyBuff isGroupOpen: explicit pin > forced open > follow run.
            final bool resolvedOpen = resolveProcessOpen(
              explicitOpen: widget.processGroupExplicitOpen,
              forcedOpen: model.forcedOpen,
              keepOpen: model.keepOpen,
              live: model.live,
              autoCollapse: settings.autoCollapseThinking,
            );

            final Widget processGroup = Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: ProcessGroupCard(
                live: model.live,
                open: resolvedOpen,
                // One elapsed timer for the whole process (2026-10-05). Start:
                // the FIRST process event (first tool call or first thinking
                // token) — anchoring on reasoning alone would drop a
                // tool-first turn's leading tool time. End: the instant the
                // PROCESS finished — the last segment / tool call — not the
                // thinking pause, so the number counts the tools and never
                // rewinds on completion.
                startAt: resolveProcessStartAt(
                  processStartedAt: widget.reasoningProcessStartedAt,
                  reasoningStartAt: widget.reasoningStartAt,
                ),
                finishedAt: resolveProcessFinishedAt(
                  live: model.live,
                  processFinishedAt: widget.reasoningProcessFinishedAt,
                  reasoningFinishedAt: widget.reasoningFinishedAt,
                ),
                onToggle: widget.onToggleProcessGroup == null
                    ? null
                    : () => widget.onToggleProcessGroup!(
                        resolvedOpen,
                        model.forcedOpen,
                      ),
                reviewSummary: answerReview == null
                    ? null
                    : _reviewSummary(l10n, answerReview),
                children: [
                  for (final entry in model.entries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: switch (entry) {
                        ThoughtEntry(
                          :final text,
                          :final streaming,
                          :final expanded,
                          :final onToggle,
                        ) =>
                          _ReasoningSection(
                            text: text,
                            expanded: expanded,
                            loading: streaming,
                            isParentStreaming: isStreaming,
                            onToggle: onToggle,
                          ),
                        ToolEntry(:final tool) => _ToolCallItem(
                          part: tools[tool.index],
                          onRegenerate: widget.onRegenerate,
                          assistantMessageId: widget.message.id,
                          modelId: widget.message.modelId,
                          providerId: widget.message.providerId,
                          // While a message streams, its newest successful
                          // plan is the live plan — the parent's
                          // `latestTodoMessageId` is only recomputed on full
                          // rebuilds, not on streaming tool-part updates.
                          // Null means the list has not resolved a plan yet;
                          // treat the last successful card as the latest.
                          isLatestPlan:
                              (widget.latestTodoMessageId == null ||
                                  widget.message.isStreaming ||
                                  widget.message.id ==
                                      widget.latestTodoMessageId) &&
                              tool.index == _lastSuccessfulTodoPartIndex(tools),
                          onSubmitAskUserAnswer: widget.onSubmitAskUserAnswer,
                          onResolveApproval: widget.onResolveApproval,
                          onToolDetailLoaded: widget.onToolDetailLoaded,
                          onContinueSubagent: widget.onContinueSubagent,
                        ),
                      },
                    ),
                  if (answerReview != null)
                    AnswerReviewCard(data: answerReview),
                ],
              ),
            );
            return <Widget>[processGroup, const SizedBox(height: 10)];
          }(),
          // Message content with markdown support (fill available width)
          Container(
            width: double.infinity,
            child: _buildAssistantBubbleContainer(
              context: context,
              child:
                  (widget.message.isStreaming &&
                      visualContent.isEmpty &&
                      generatedImages.isEmpty)
                  ? Align(
                      alignment: Alignment.centerLeft,
                      child: Semantics(
                        label: l10n.chatMessageWidgetThinking,
                        child: widget.hideStreamingIndicator
                            ? const SizedBox(height: 16)
                            : const LoadingIndicator(),
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (generatedImages.isNotEmpty) ...[
                          GeneratedImagesInline(paths: generatedImages),
                          if (visualContent.isNotEmpty)
                            const SizedBox(height: 10),
                        ],
                        Builder(
                          builder: (context) {
                            final bool isDesktop =
                                defaultTargetPlatform == TargetPlatform.macOS ||
                                defaultTargetPlatform ==
                                    TargetPlatform.windows ||
                                defaultTargetPlatform == TargetPlatform.linux;
                            final double baseAssistant = isDesktop
                                ? 14.0
                                : 15.7;
                            final contentWidget = DefaultTextStyle.merge(
                              style: TextStyle(
                                fontSize: baseAssistant,
                                height: 1.5,
                              ),
                              child: MarkdownWithCodeHighlight(
                                text: visualContent,
                                onCitationTap: (id) => _handleCitationTap(id),
                                baseStyle: TextStyle(
                                  fontSize: baseAssistant,
                                  height: 1.5,
                                ),
                                isStreaming: widget.message.isStreaming,
                              ),
                            );
                            return RepaintBoundary(
                              child: widget.message.isStreaming
                                  ? contentWidget
                                  : SelectionArea(
                                      key: ValueKey(
                                        'assistant_${widget.message.id}',
                                      ),
                                      child: contentWidget,
                                    ),
                            );
                          },
                        ),
                        // Inline sources removed; show a summary card at bottom instead
                        if (widget.message.isStreaming)
                          Padding(
                            padding: const EdgeInsets.only(left: 4),
                            child: widget.hideStreamingIndicator
                                ? const SizedBox(height: 16)
                                : const LoadingIndicator(),
                          ),
                        // Translation section (collapsible)
                        if (hasTranslation) ...[
                          const SizedBox(height: 12),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              // Match reasoning section background; no border
                              color: Theme.of(context)
                                  .colorScheme
                                  .primaryContainer
                                  .withOpacity(
                                    Theme.of(context).brightness ==
                                            Brightness.dark
                                        ? 0.25
                                        : 0.30,
                                  ),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: AnimatedSize(
                              duration: const Duration(milliseconds: 300),
                              curve: const Cubic(0.2, 0.8, 0.2, 1),
                              alignment: Alignment.topCenter,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  IosCardPress(
                                    onTap: widget.onToggleTranslation,
                                    borderRadius: BorderRadius.circular(12),
                                    baseColor: Colors.transparent,
                                    pressedBlendStrength: 0.12,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Lucide.Languages,
                                          size: 16,
                                          color: cs.secondary,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          l10n.chatMessageWidgetTranslation,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: cs.secondary,
                                          ),
                                        ),
                                        const Spacer(),
                                        Icon(
                                          widget.translationExpanded
                                              ? Lucide.ChevronDown
                                              : Lucide.ChevronRight,
                                          size: 18,
                                          color: cs.secondary,
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (widget.translationExpanded) ...[
                                    const SizedBox(height: 8),
                                    if (isTranslating)
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          8,
                                          2,
                                          8,
                                          6,
                                        ),
                                        child: Row(
                                          children: [
                                            const LoadingIndicator(),
                                            const SizedBox(width: 8),
                                            Builder(
                                              builder: (context) {
                                                final bool isDesktop =
                                                    defaultTargetPlatform ==
                                                        TargetPlatform.macOS ||
                                                    defaultTargetPlatform ==
                                                        TargetPlatform
                                                            .windows ||
                                                    defaultTargetPlatform ==
                                                        TargetPlatform.linux;
                                                return Text(
                                                  l10n.chatMessageWidgetTranslating,
                                                  style: TextStyle(
                                                    fontSize: isDesktop
                                                        ? 14.0
                                                        : 15.5,
                                                    color: cs.onSurface
                                                        .withOpacity(0.5),
                                                    fontStyle: FontStyle.italic,
                                                  ),
                                                );
                                              },
                                            ),
                                          ],
                                        ),
                                      )
                                    else
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          8,
                                          2,
                                          8,
                                          6,
                                        ),
                                        child: RepaintBoundary(
                                          child: Builder(
                                            builder: (context) {
                                              final bool isDesktop =
                                                  defaultTargetPlatform ==
                                                      TargetPlatform.macOS ||
                                                  defaultTargetPlatform ==
                                                      TargetPlatform.windows ||
                                                  defaultTargetPlatform ==
                                                      TargetPlatform.linux;
                                              final double baseTranslation =
                                                  isDesktop ? 14.0 : 15.5;
                                              final bool translationInProgress =
                                                  translationText ==
                                                  AppLocalizations.of(
                                                    context,
                                                  )!.chatMessageWidgetTranslating;
                                              final translationWidget =
                                                  DefaultTextStyle.merge(
                                                    style: TextStyle(
                                                      fontSize: baseTranslation,
                                                      height: 1.4,
                                                    ),
                                                    child: MarkdownWithCodeHighlight(
                                                      text: translationText!,
                                                      onCitationTap: (id) =>
                                                          _handleCitationTap(
                                                            id,
                                                          ),
                                                      baseStyle: TextStyle(
                                                        fontSize:
                                                            baseTranslation,
                                                        height: 1.4,
                                                      ),
                                                      isStreaming:
                                                          widget
                                                              .message
                                                              .isStreaming ||
                                                          translationInProgress,
                                                    ),
                                                  );
                                              return (widget
                                                          .message
                                                          .isStreaming ||
                                                      translationInProgress)
                                                  ? translationWidget
                                                  : SelectionArea(
                                                      key: ValueKey(
                                                        'translation_${widget.message.id}',
                                                      ),
                                                      child: translationWidget,
                                                    );
                                            },
                                          ),
                                        ),
                                      ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
          // Plan M4: the last assistant turn may carry the re-login recovery
          // card. The card is gated per message by OAuthRecoveryRegistry and
          // is a no-op for API-key providers.
          if (widget.showOAuthRecovery)
            Builder(
              builder: (context) {
                final providerId = widget.message.providerId;
                if (providerId == null || providerId.isEmpty) {
                  return const SizedBox.shrink();
                }
                final cfg = context
                    .watch<SettingsProvider>()
                    .providerConfigs[providerId];
                if (cfg == null || cfg.oauthProvider == null) {
                  return const SizedBox.shrink();
                }
                return OAuthMessageRecovery(
                  messageId: widget.message.id,
                  config: cfg,
                  onRetry: widget.onRegenerate,
                );
              },
            ),
          if (_messageFileRecords().isNotEmpty)
            _buildFileCardsSection(_messageFileRecords()),
          // Sources summary card (tap to open full citations)
          if (_allSearchItems().isNotEmpty) ...[
            const SizedBox(height: 8),
            _SourcesSummaryCard(
              count: _allSearchItems().length,
              items: _allSearchItems(),
              onTap: () => _showCitationsSheet(_allSearchItems()),
            ),
          ],
          // Action buttons (hidden while generating)
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, anim) => SizeTransition(
              sizeFactor: anim,
              axisAlignment: -1,
              child: FadeTransition(opacity: anim, child: child),
            ),
            child: widget.message.isStreaming
                ? const SizedBox.shrink()
                : Padding(
                    key: const ValueKey('assistant-actions'),
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 28,
                          height: 28,
                          child: Center(
                            child: IosIconButton(
                              size: 16,
                              padding: EdgeInsets.all(4),
                              icon: Lucide.Copy,
                              color: cs.onSurface.withOpacity(0.9),
                              onTap:
                                  widget.onCopy ??
                                  () async {
                                    await _copyFormattedText(
                                      widget.message.content,
                                    );
                                    if (mounted) {
                                      showAppSnackBar(
                                        context,
                                        message: l10n
                                            .chatMessageWidgetCopiedToClipboard,
                                        type: NotificationType.success,
                                      );
                                    }
                                  },
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        SizedBox(
                          width: 28,
                          height: 28,
                          child: Center(
                            child: IosIconButton(
                              size: 16,
                              padding: EdgeInsets.all(4),
                              icon: Lucide.RefreshCw,
                              color: cs.onSurface.withOpacity(0.9),
                              onTap: widget.onRegenerate,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Consumer<TtsProvider>(
                          builder: (context, tts, _) {
                            final ttsActive = tts.playbackState.isActive;
                            return SizedBox(
                              width: 28,
                              height: 28,
                              child: Center(
                                child: IosIconButton(
                                  size: 16,
                                  padding: EdgeInsets.all(4),
                                  onTap: widget.onSpeak,
                                  color: cs.onSurface.withOpacity(0.9),
                                  builder: (color) => AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 200),
                                    transitionBuilder: (child, anim) =>
                                        ScaleTransition(
                                          scale: anim,
                                          child: FadeTransition(
                                            opacity: anim,
                                            child: child,
                                          ),
                                        ),
                                    child: Icon(
                                      ttsActive
                                          ? Lucide.CircleStop
                                          : Lucide.Volume2,
                                      key: ValueKey(
                                        ttsActive ? 'stop' : 'speak',
                                      ),
                                      size: 16,
                                      color: color,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(width: 6),
                        SizedBox(
                          width: 28,
                          height: 28,
                          child: Center(
                            child: GestureDetector(
                              key: _translateBtnKey2,
                              onTapDown: (d) {
                                final isDesktop =
                                    defaultTargetPlatform ==
                                        TargetPlatform.macOS ||
                                    defaultTargetPlatform ==
                                        TargetPlatform.windows ||
                                    defaultTargetPlatform ==
                                        TargetPlatform.linux;
                                if (isDesktop) {
                                  try {
                                    DesktopMenuAnchor.setPosition(
                                      d.globalPosition,
                                    );
                                  } catch (_) {}
                                }
                              },
                              onTap: () {
                                final isDesktop =
                                    defaultTargetPlatform ==
                                        TargetPlatform.macOS ||
                                    defaultTargetPlatform ==
                                        TargetPlatform.windows ||
                                    defaultTargetPlatform ==
                                        TargetPlatform.linux;
                                if (isDesktop) {
                                  _setAnchorFromKey(_translateBtnKey2);
                                }
                                widget.onTranslate?.call();
                              },
                              child: IosIconButton(
                                size: 16,
                                padding: EdgeInsets.all(4),
                                icon: Lucide.Languages,
                                color: cs.onSurface.withOpacity(0.9),
                                onTap: null,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        SizedBox(
                          width: 28,
                          height: 28,
                          child: Center(
                            child: GestureDetector(
                              key: _moreBtnKey2,
                              onTapDown: (d) {
                                final isDesktop =
                                    defaultTargetPlatform ==
                                        TargetPlatform.macOS ||
                                    defaultTargetPlatform ==
                                        TargetPlatform.windows ||
                                    defaultTargetPlatform ==
                                        TargetPlatform.linux;
                                if (isDesktop) {
                                  try {
                                    DesktopMenuAnchor.setPosition(
                                      d.globalPosition,
                                    );
                                  } catch (_) {}
                                }
                              },
                              onTap: () {
                                final isDesktop =
                                    defaultTargetPlatform ==
                                        TargetPlatform.macOS ||
                                    defaultTargetPlatform ==
                                        TargetPlatform.windows ||
                                    defaultTargetPlatform ==
                                        TargetPlatform.linux;
                                if (isDesktop) {
                                  _setAnchorFromKey(_moreBtnKey2);
                                }
                                widget.onMore?.call();
                              },
                              child: IosIconButton(
                                size: 16,
                                padding: EdgeInsets.all(4),
                                icon: Lucide.Ellipsis,
                                color: cs.onSurface.withOpacity(0.9),
                                onTap: null,
                              ),
                            ),
                          ),
                        ),
                        if ((widget.versionCount ?? 1) > 1) ...[
                          const SizedBox(width: 6),
                          _BranchSelector(
                            index: widget.versionIndex ?? 0,
                            total: widget.versionCount ?? 1,
                            onPrev: widget.onPrevVersion,
                            onNext: widget.onNextVersion,
                          ),
                        ],
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  // Try resolve citation id -> url from all search_web/builtin_search tool results of this assistant message
  void _handleCitationTap(String id) async {
    final l10n = AppLocalizations.of(context)!;
    final items = _allSearchItems();
    Map<String, dynamic>? match = items
        .cast<Map<String, dynamic>?>()
        .firstWhere(
          (e) => (e?['id']?.toString() ?? '') == id,
          orElse: () => null,
        );

    // Fallbacks for models that don't strictly follow "index:id":
    // 1) If id is actually an index number, match by item.index.
    // 2) If id itself looks like a URL, open it directly.
    String? url = match?['url']?.toString();
    if (url == null || url.isEmpty) {
      final idx = int.tryParse(id.trim());
      if (idx != null) {
        match = items.cast<Map<String, dynamic>?>().firstWhere(
          (e) => (e?['index']?.toString() ?? '') == idx.toString(),
          orElse: () => null,
        );
        url = match?['url']?.toString();
      }
    }
    if ((url == null || url.isEmpty) &&
        (id.contains('/') || id.contains('.'))) {
      url = id;
    }

    if (url == null || url.isEmpty) {
      if (context.mounted) {
        showAppSnackBar(
          context,
          message: l10n.chatMessageWidgetCitationNotFound,
          type: NotificationType.warning,
        );
      }
      return;
    }
    try {
      final uri = _tryNormalizeExternalUri(url);
      if (uri == null) {
        if (!context.mounted) return;
        showAppSnackBar(
          context,
          message: l10n.chatMessageWidgetOpenLinkError,
          type: NotificationType.error,
        );
        return;
      }
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) {
        showAppSnackBar(
          context,
          message: l10n.chatMessageWidgetCannotOpenUrl(uri.toString()),
          type: NotificationType.error,
        );
      }
    } catch (_) {
      if (context.mounted) {
        showAppSnackBar(
          context,
          message: l10n.chatMessageWidgetOpenLinkError,
          type: NotificationType.error,
        );
      }
    }
  }

  /// Index of the last SUCCESSFUL `write_todos` part in this message (-1 when
  /// none). A failed retry after a valid plan must not hide the valid card
  /// behind the "only the latest plan opens" rule (Phase 3-3).
  int _lastSuccessfulTodoPartIndex(List<ToolUIPart> parts) {
    for (var i = parts.length - 1; i >= 0; i--) {
      if (isSuccessfulTodoToolPart(parts[i])) return i;
    }
    return -1;
  }

  // Extract items from all search_web or builtin_search tool results for this assistant message
  List<Map<String, dynamic>> _allSearchItems() {
    final parts = widget.toolParts ?? const <ToolUIPart>[];
    if (parts.isEmpty && _loadedSearchItems.isEmpty) {
      return const <Map<String, dynamic>>[];
    }

    final out = <Map<String, dynamic>>[];
    final seen = <String>{};

    for (final item in _loadedSearchItems) {
      final key = (item['id'] ?? item['url'] ?? '').toString();
      if (key.isNotEmpty && !seen.add(key)) continue;
      out.add(item);
    }

    for (int i = parts.length - 1; i >= 0; i--) {
      final p = parts[i];
      if ((p.toolName != 'search_web' && p.toolName != 'builtin_search') ||
          (p.content?.isNotEmpty ?? false) == false) {
        continue;
      }
      try {
        final obj = jsonDecode(p.content!) as Map<String, dynamic>;
        final arr = obj['items'] as List? ?? const <dynamic>[];
        for (final it in arr) {
          if (it is! Map) continue;
          final m = it.cast<String, dynamic>();
          final key = (m['id'] ?? m['url'] ?? '').toString();
          if (key.isNotEmpty) {
            if (!seen.add(key)) continue;
          }
          out.add(m);
        }
      } catch (_) {}
    }
    return out;
  }

  void _showCitationsSheet(List<Map<String, dynamic>> items) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final bool isDesktop =
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux;

    if (isDesktop) {
      showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (ctx) {
          return Dialog(
            elevation: 12,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 24,
              vertical: 24,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: 420,
                maxWidth: 640,
                maxHeight: 680,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Material(
                  color: cs.surface,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                        child: Row(
                          children: [
                            Icon(Lucide.BookOpen, size: 18, color: cs.primary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                l10n.chatMessageWidgetCitationsTitle(
                                  items.length,
                                ),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Tooltip(
                              message: l10n.mcpPageClose,
                              child: IconButton(
                                icon: Icon(
                                  Lucide.X,
                                  size: 18,
                                  color: cs.onSurface.withOpacity(0.75),
                                ),
                                onPressed: () => Navigator.of(ctx).maybePop(),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      // Body
                      Flexible(
                        fit: FlexFit.loose,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          child: Scrollbar(
                            child: SingleChildScrollView(
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    for (int i = 0; i < items.length; i++)
                                      _SourceRow(
                                        index: (items[i]['index'] ?? (i + 1))
                                            .toString(),
                                        title: (items[i]['title'] ?? '')
                                            .toString(),
                                        url: (items[i]['url'] ?? '').toString(),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      );
      return;
    }

    // Mobile: custom expandable bottom sheet. The header/handle area drags
    // the sheet (60% ↔ 90%, two-stage swipe-down to close), while the source
    // list keeps its own scroll controller so content scrolls at any height.
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => LayoutBuilder(
        builder: (_, constraints) =>
            _CitationsSheet(items: items, maxHeight: constraints.maxHeight),
      ),
    );
  }

  Widget _buildAssistantAvatar(ColorScheme cs) {
    final av = (widget.assistantAvatar ?? '').trim();
    if (av.isNotEmpty) {
      if (av.startsWith('http')) {
        return FutureBuilder<String?>(
          future: AvatarCache.getPath(av),
          builder: (ctx, snap) {
            final p = snap.data;
            if (p != null && File(p).existsSync()) {
              return ClipOval(
                child: Image.file(
                  File(p),
                  width: 32,
                  height: 32,
                  fit: BoxFit.cover,
                ),
              );
            }
            return ClipOval(
              child: Image.network(
                av,
                width: 32,
                height: 32,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _assistantInitial(cs),
              ),
            );
          },
        );
      }
      if (av.startsWith('/') || av.contains(':')) {
        final fixed = SandboxPathResolver.fix(av);
        final f = File(fixed);
        if (f.existsSync()) {
          return ClipOval(
            child: Image.file(f, width: 32, height: 32, fit: BoxFit.cover),
          );
        }
        return _assistantInitial(cs);
      }
      // treat as emoji or single char label
      final bool isIOS = defaultTargetPlatform == TargetPlatform.iOS;
      final double fs = 18;
      final Offset? nudge = isIOS ? Offset(fs * 0.065, fs * -0.05) : null;
      return Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: cs.primary.withOpacity(0.1),
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: EmojiText(
          av.characters.take(1).toString(),
          fontSize: fs,
          optimizeEmojiAlign: true,
          nudge: nudge,
        ),
      );
    }
    return _assistantInitial(cs);
  }

  Widget _assistantInitial(ColorScheme cs) {
    final name = (widget.assistantName ?? '').trim();
    final ch = name.isNotEmpty ? name.characters.first.toUpperCase() : 'A';
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: cs.primary.withOpacity(0.1),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        ch,
        style: TextStyle(color: cs.primary, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _buildVideoAssistantMessage() {
    final part = widget.videoPart!;
    return VideoGenerationCard(
      part: part,
      onCancel: widget.onVideoCancel,
      onRetryDownload: widget.onVideoRetryDownload,
      onRegenerate: widget.onVideoRegenerate,
      onDelete: widget.onVideoDelete,
      onLoadPrompt: widget.onVideoLoadPrompt,
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    if (widget.message.role == 'user') return _buildUserMessage();
    if (widget.message.role == 'tool') {
      return settings.showToolCards
          ? _buildToolMessage()
          : const SizedBox.shrink();
    }
    if (widget.videoPart != null) return _buildVideoAssistantMessage();
    return _buildAssistantMessage();
  }
}

class _AnimatedPopup extends StatefulWidget {
  const _AnimatedPopup({required this.child});
  final Widget child;

  @override
  State<_AnimatedPopup> createState() => _AnimatedPopupState();
}

class _AnimatedPopupState extends State<_AnimatedPopup> {
  double _opacity = 0.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _opacity = 1.0;
      });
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

class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.icon,
    required this.label,
    this.onTap,
    this.danger = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = danger ? Colors.red.shade600 : cs.onSurface;
    final ic = danger ? Colors.red.shade600 : cs.onSurface.withOpacity(0.9);
    // iOS-style press effect: no ripple. Use transparent base and a subtle
    // pressed blend inside the blurred/glass menu container.
    return IosCardPress(
      borderRadius: BorderRadius.zero,
      baseColor: Colors.transparent,
      onTap: () {
        try {
          Haptics.light();
        } catch (_) {}
        onTap?.call();
      },
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.centerLeft,
        child: Row(
          children: [
            Icon(icon, size: 18, color: ic),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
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
    );
  }
}

class _BranchSelector extends StatelessWidget {
  const _BranchSelector({
    required this.index,
    required this.total,
    this.onPrev,
    this.onNext,
  });
  final int index; // zero-based
  final int total;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final canPrev = index > 0;
    final canNext = index < total - 1;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 28,
          height: 28,
          child: Center(
            child: IosIconButton(
              size: 16,
              enabled: canPrev,
              color: cs.onSurface,
              icon: Lucide.ChevronLeft,
              onTap: canPrev ? onPrev : null,
            ),
          ),
        ),
        SizedBox(
          width: 28,
          height: 28,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${index + 1}/$total',
                style: TextStyle(
                  fontSize: 12,
                  color: cs.onSurface.withOpacity(0.8),
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                softWrap: false,
              ),
            ),
          ),
        ),
        SizedBox(
          width: 28,
          height: 28,
          child: Center(
            child: IosIconButton(
              size: 16,
              enabled: canNext,
              color: cs.onSurface,
              icon: Lucide.ChevronRight,
              onTap: canNext ? onNext : null,
            ),
          ),
        ),
      ],
    );
  }
}

// Pulsing 3-dot loading indicator for chat thinking states (shared)
class LoadingIndicator extends StatefulWidget {
  const LoadingIndicator({super.key});
  @override
  State<LoadingIndicator> createState() => _LoadingIndicatorState();
}

class _LoadingIndicatorState extends State<LoadingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1100),
      vsync: this,
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _dotValue(int index) {
    final phase = (_controller.value - index * 0.22) * 2 * math.pi;
    return (math.sin(phase) + 1) / 2; // 0 -> 1 wave
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final base = cs.primary;

    return SizedBox(
      height: 16,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(3, (i) {
              final wave = _dotValue(i);
              final double scale = 0.85 + 0.15 * wave; // subtle breathing
              final double opacity = 0.45 + 0.45 * wave;
              return Padding(
                padding: EdgeInsets.only(right: i == 2 ? 0 : 6),
                child: Transform.scale(
                  scale: scale,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: base.withOpacity(opacity),
                    ),
                  ),
                ),
              );
            }),
          );
        },
      ),
    );
  }
}

class _ParsedUserContent {
  final String text;
  final List<String> images;
  final List<_DocRef> docs;
  _ParsedUserContent(this.text, this.images, this.docs);
}

class _DocRef {
  final String path;
  final String fileName;
  final String mime;
  _DocRef({required this.path, required this.fileName, required this.mime});
}

/// P1-1 tail: the post-execution change section shared by the desktop dialog
/// and the mobile sheet. Rendered from the persisted unified diff only.
Widget _buildToolDiffSection(BuildContext context, String diffText) {
  final l10n = AppLocalizations.of(context)!;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final cs = Theme.of(context).colorScheme;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        l10n.chatMessageWidgetDiff,
        style: TextStyle(fontSize: 12, color: cs.onSurface.withOpacity(0.6)),
      ),
      const SizedBox(height: 6),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isDark ? Colors.white10 : const Color(0xFFF7F7F9),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: cs.outlineVariant.withOpacity(0.2)),
        ),
        child: SelectableText(
          diffText,
          style: const TextStyle(
            fontSize: 11.5,
            fontFamily: 'monospace',
            height: 1.35,
          ),
        ),
      ),
      const SizedBox(height: 12),
    ],
  );
}

// UI data for MCP tool calls/results
class ToolUIPart {
  final String id;
  final String toolName;
  final Map<String, dynamic> arguments;
  final String? content; // null means still loading/result not yet available
  final bool loading;

  /// True when [content] is the full persisted result (live streaming, or an
  /// eager approval/answer payload). A restored completed part starts false;
  /// its body is loaded when the card is expanded (§9.5).
  final bool contentLoaded;

  /// Character count from the summary; kept in sync when the body loads.
  final int contentLength;

  /// Persisted part status (`pending`/`completed`/`interrupted`/`denied`), or
  /// null for a live tool part.
  final String? status;

  /// First 256 chars of the serialized arguments (persisted parts). Used to
  /// recover short arguments without loading the full body.
  final String? argumentsPreview;

  /// UI-only search trace: display name of the provider that actually served
  /// a `search_web` result (multi-provider dispatch), null otherwise.
  final String? searchProvider;

  /// UI-only search trace: originally-preferred provider when the search was
  /// switched to another provider (fallback), null otherwise.
  final String? searchFallbackFrom;

  /// UI-only web fetch trace: display name of the source that served the page
  /// (`Local` or a Tier-2 provider), null otherwise.
  final String? webFetchSource;

  /// P1-1 tail: post-execution diff totals (card title) and the rendered
  /// unified diff body once loaded for the detail dialog.
  final int? diffAdded;
  final int? diffRemoved;
  final String? diffText;

  /// file_view_image Stage 1: absolute path of the viewed image (UI-only
  /// extras), rendered as a thumbnail on the card and a preview in the
  /// detail dialog.
  final String? imagePath;

  /// A helper's image-tool output (spawn/delegate cards): first generated
  /// path plus the number of images, written as UI-only extras so the card
  /// can show a thumbnail and a `+N` badge without parsing the JSON body.
  final String? generatedImagePath;
  final int? generatedImageCount;

  /// Stage 3: last send-time image status (`state`/`detail`/`modelId`/`at`).
  /// UI-only; restored from persistent extras so the badge survives restart.
  final Map<String, dynamic>? imageSend;

  /// P1-2: helper trace for `spawn_subagent` (status/profile/steps/tokens +
  /// per-tool items). UI-only; never replayed to a model.
  final Map<String, dynamic>? subagentTrace;

  /// P1-1 (2026-11-10): the decision was accepted and the tool is executing.
  /// UI-only; never persisted. The approval card hides its buttons and shows
  /// progress while this is true, so a long shell command cannot invite a
  /// second tap.
  final bool approvalExecuting;

  const ToolUIPart({
    required this.id,
    required this.toolName,
    required this.arguments,
    this.content,
    this.loading = false,
    bool? contentLoaded,
    int? contentLength,
    this.status,
    this.argumentsPreview,
    this.searchProvider,
    this.searchFallbackFrom,
    this.webFetchSource,
    this.diffAdded,
    this.diffRemoved,
    this.diffText,
    this.imagePath,
    this.generatedImagePath,
    this.generatedImageCount,
    this.imageSend,
    this.subagentTrace,
    this.approvalExecuting = false,
  }) : contentLoaded = contentLoaded ?? (content != null),
       contentLength = contentLength ?? (content?.length ?? 0);

  /// UI-only field flips (approval executing). Nullable fields keep their
  /// current value when omitted (`??`), so this cannot clear `content` or
  /// `status`; terminal rewrites construct a new part instead.
  ToolUIPart copyWith({
    Map<String, dynamic>? arguments,
    String? content,
    bool? loading,
    bool? contentLoaded,
    int? contentLength,
    String? status,
    String? argumentsPreview,
    Map<String, dynamic>? imageSend,
    Map<String, dynamic>? subagentTrace,
    String? imagePath,
    String? generatedImagePath,
    int? generatedImageCount,
    String? diffText,
    bool? approvalExecuting,
  }) {
    return ToolUIPart(
      id: id,
      toolName: toolName,
      arguments: arguments ?? this.arguments,
      content: content ?? this.content,
      loading: loading ?? this.loading,
      contentLoaded: contentLoaded ?? this.contentLoaded,
      contentLength: contentLength ?? this.contentLength,
      status: status ?? this.status,
      argumentsPreview: argumentsPreview ?? this.argumentsPreview,
      searchProvider: searchProvider,
      searchFallbackFrom: searchFallbackFrom,
      webFetchSource: webFetchSource,
      diffAdded: diffAdded,
      diffRemoved: diffRemoved,
      diffText: diffText ?? this.diffText,
      imagePath: imagePath ?? this.imagePath,
      generatedImagePath: generatedImagePath ?? this.generatedImagePath,
      generatedImageCount: generatedImageCount ?? this.generatedImageCount,
      imageSend: imageSend ?? this.imageSend,
      subagentTrace: subagentTrace ?? this.subagentTrace,
      approvalExecuting: approvalExecuting ?? this.approvalExecuting,
    );
  }

  /// Merges a lazily loaded `loadToolEventDetail` payload into this part.
  ///
  /// The persisted row is the source of truth, but missing fields keep their
  /// current values so a partial decode cannot wipe a live card. The detail
  /// dialog and the timeline write-back both use this method so their field
  /// mapping cannot drift apart.
  ToolUIPart withLoadedDetail(Map<String, dynamic> detail) {
    final rawArguments = detail['arguments'];
    final mergedArguments = rawArguments is Map && rawArguments.isNotEmpty
        ? rawArguments.map((k, v) => MapEntry(k.toString(), v))
        : arguments;
    final rawImageSend = detail['imageSend'];
    final mergedImageSend = rawImageSend is Map
        ? rawImageSend.map((k, v) => MapEntry(k.toString(), v))
        : imageSend;
    final loadedContent = detail['content']?.toString();
    final mergedContent = loadedContent ?? content;
    return copyWith(
      arguments: mergedArguments,
      content: mergedContent,
      contentLoaded: true,
      contentLength: mergedContent?.length ?? contentLength,
      diffText: detail['diffText']?.toString(),
      imagePath: detail['imagePath']?.toString(),
      generatedImagePath: detail['generatedImagePath']?.toString(),
      generatedImageCount: int.tryParse(
        (detail['generatedImageCount'] ?? '').toString(),
      ),
      imageSend: mergedImageSend,
    );
  }
}

/// P1-2: `12.3k` / `1.2M` / `900` for the helper trace line.
String _formatTokenCount(int tokens) {
  if (tokens >= 1000000) {
    return '${(tokens / 1000000).toStringAsFixed(1)}M';
  }
  if (tokens >= 1000) {
    return '${(tokens / 1000).toStringAsFixed(1)}k';
  }
  return '$tokens';
}

/// P1-2: expandable per-tool helper trace under the collapsed card row.
/// Rows carry tool name / duration / result size only — never arguments.
class SubagentTraceExpander extends StatefulWidget {
  const SubagentTraceExpander({required this.trace, required this.color});

  final Map<String, dynamic> trace;
  final Color color;

  @override
  State<SubagentTraceExpander> createState() => _SubagentTraceExpanderState();
}

class _SubagentTraceExpanderState extends State<SubagentTraceExpander> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final rawItems = widget.trace['items'];
    final items = rawItems is List ? rawItems : const [];
    final running = (widget.trace['running'] ?? '').toString();
    final more = widget.trace['more'] is num
        ? (widget.trace['more'] as num).toInt()
        : 0;
    final hasContent = items.isNotEmpty || running.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedRotation(
                  turns: _open ? 0.25 : 0,
                  duration: const Duration(milliseconds: 160),
                  child: Icon(
                    Lucide.ChevronRight,
                    size: 12,
                    color: widget.color.withOpacity(0.7),
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  l10n.subagentTraceTitle,
                  style: TextStyle(
                    fontSize: 11,
                    color: widget.color.withOpacity(0.7),
                  ),
                ),
                if (running.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 10,
                    height: 10,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.6,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        widget.color.withOpacity(0.7),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (_open)
          Padding(
            padding: const EdgeInsets.only(left: 16, top: 2, bottom: 4),
            child: !hasContent
                ? Text(
                    l10n.subagentTraceEmpty,
                    style: TextStyle(
                      fontSize: 11,
                      color: widget.color.withOpacity(0.6),
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final item in items)
                        if (item is Map)
                          _SubagentTraceToolRow(
                            tool: (item['t'] ?? 'tool').toString(),
                            durationMs: item['ms'] is num
                                ? (item['ms'] as num).toInt()
                                : 0,
                            resultChars: item['chars'] is num
                                ? (item['chars'] as num).toInt()
                                : 0,
                            color: widget.color,
                          ),
                      if (running.isNotEmpty)
                        _SubagentTraceToolRow(
                          tool: running,
                          color: widget.color,
                          running: true,
                        ),
                      if (more > 0)
                        Text(
                          l10n.subagentTraceMore(more.toString()),
                          style: TextStyle(
                            fontSize: 10.5,
                            color: widget.color.withOpacity(0.55),
                          ),
                        ),
                    ],
                  ),
          ),
      ],
    );
  }
}

/// One child tool action rendered like the parent's compact tool cards:
/// icon + localized tool name + duration/result size. No arguments are shown
/// (A6); the card is purely an observability surface.
class _SubagentTraceToolRow extends StatelessWidget {
  const _SubagentTraceToolRow({
    required this.tool,
    required this.color,
    this.durationMs = 0,
    this.resultChars = 0,
    this.running = false,
  });

  final String tool;
  final Color color;
  final int durationMs;
  final int resultChars;
  final bool running;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.055),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.14)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: running
                ? CircularProgressIndicator(
                    strokeWidth: 1.6,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      color.withOpacity(0.8),
                    ),
                  )
                : Icon(toolIcon(tool), size: 15, color: color.withOpacity(0.9)),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Tooltip(
              message: tool,
              child: Text(
                toolDisplayName(l10n, tool),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: color,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 140),
            child: Text(
              running
                  ? l10n.subagentTraceRunning
                  : l10n.subagentTraceStepMeta(
                      durationMs.toString(),
                      resultChars.toString(),
                    ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 10.5,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
                color: color.withOpacity(0.65),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

List<SubagentProfile> _safeSubagentProfiles(SettingsProvider settings) {
  try {
    return settings.subagentProfiles;
  } catch (_) {
    return SubagentProfiles.builtIns;
  }
}

/// Resolve a subagent profile id to its current display name.
///
/// A profile's `id` is immutable once created so existing sessions and stored
/// tool traces keep their link when the user renames the profile. UI cards must
/// resolve the id through the active profile registry so renamed profiles show
/// their current `name` instead of the original slug, falling back to the raw
/// id only when the profile no longer exists.
@visibleForTesting
String resolveSubagentProfileDisplayName(
  String profileId,
  Iterable<SubagentProfile> profiles,
) {
  final id = profileId.trim();
  if (id.isEmpty) return '';
  final profile = SubagentProfiles.resolve(id, profiles);
  final name = (profile?.name ?? '').trim();
  return name.isNotEmpty ? name : id;
}

/// P1-2: compact one-line summary shown under a `spawn_subagent` tool card.
@visibleForTesting
String formatSubagentTraceSummary(
  AppLocalizations l10n,
  Map<String, dynamic> trace, {
  required Iterable<SubagentProfile> profiles,
  Map<String, dynamic> arguments = const <String, dynamic>{},
}) {
  final traceProfile = (trace['profile'] ?? '').toString().trim();
  final argAgent = (arguments['agent'] ?? '').toString().trim();
  final rawProfileId = traceProfile.isNotEmpty ? traceProfile : argAgent;
  String? leadingLabel;
  if (rawProfileId.isNotEmpty) {
    leadingLabel = resolveSubagentProfileDisplayName(rawProfileId, profiles);
  } else {
    final rawRole = (arguments['role'] ?? '').toString().trim();
    if (rawRole.isNotEmpty) {
      final firstLine = rawRole.split('\n').first.trim();
      if (firstLine.isNotEmpty) {
        final runes = firstLine.runes.toList(growable: false);
        leadingLabel = runes.length > 40
            ? '${String.fromCharCodes(runes.take(40))}…'
            : firstLine;
      }
    }
  }
  final steps = trace['steps'] is num ? (trace['steps'] as num).toInt() : 0;
  final calls = trace['toolCalls'] is num
      ? (trace['toolCalls'] as num).toInt()
      : 0;
  final tokens = trace['tokens'] is num ? (trace['tokens'] as num).toInt() : 0;
  final running = (trace['running'] ?? '').toString();
  return [
    if (leadingLabel != null && leadingLabel.isNotEmpty) leadingLabel,
    if (steps > 0) l10n.subagentTraceSteps(steps.toString()),
    if (calls > 0) l10n.subagentTraceToolCalls(calls.toString()),
    if (tokens > 0) l10n.subagentTraceTokens(_formatTokenCount(tokens)),
    if (running.isNotEmpty)
      l10n.subagentTraceRunningTool(toolDisplayName(l10n, running)),
  ].join(' · ');
}

/// User-initiated `@profile` delegation card. Sits in the process group above
/// the assistant's final answer; Continue only reuses an actually stored
/// helper session (the trace carries its id).
class DelegatedSubagentCard extends StatelessWidget {
  const DelegatedSubagentCard({required this.part, this.onContinueSubagent});

  final ToolUIPart part;
  final void Function(String profileId, String sessionId)? onContinueSubagent;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final settings = context.watch<SettingsProvider>();
    final trace = part.subagentTrace;
    final argAgent = (part.arguments['agent'] ?? '').toString().trim();
    final traceProfile = (trace?['profile'] ?? '').toString().trim();
    final profileId = argAgent.isNotEmpty ? argAgent : traceProfile;
    final resolvedName = resolveSubagentProfileDisplayName(
      profileId,
      _safeSubagentProfiles(settings),
    );
    final name = resolvedName.isNotEmpty
        ? resolvedName
        : l10n.toolNameDelegateSubagent;
    final sessionId = (trace?['sessionId'] ?? '').toString();
    final canContinue =
        !part.loading &&
        profileId.isNotEmpty &&
        sessionId.isNotEmpty &&
        onContinueSubagent != null;
    final runningTool = (trace?['running'] ?? '').toString();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
      decoration: BoxDecoration(
        color: cs.primary.withOpacity(0.055),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.primary.withOpacity(0.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 18,
                height: 18,
                child: part.loading
                    ? CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(cs.primary),
                      )
                    : Icon(
                        Lucide.UsersRoundCollaboration,
                        size: 18,
                        color: cs.primary,
                      ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.subagentDelegatedTo(name),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurface,
                      ),
                    ),
                    if (part.loading)
                      Text(
                        runningTool.isNotEmpty
                            ? l10n.subagentTraceRunningTool(
                                toolDisplayName(l10n, runningTool),
                              )
                            : l10n.subagentTraceRunning,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: cs.onSurface.withOpacity(0.62),
                        ),
                      ),
                  ],
                ),
              ),
              if (canContinue)
                Tooltip(
                  message: l10n.subagentDelegatedContinueHint,
                  child: TextButton.icon(
                    onPressed: () => onContinueSubagent!(profileId, sessionId),
                    icon: Icon(
                      Lucide.CornerDownRight,
                      size: 14,
                      color: cs.primary,
                    ),
                    label: Text(
                      l10n.subagentDelegatedContinue,
                      style: TextStyle(fontSize: 12, color: cs.primary),
                    ),
                    style: TextButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                    ),
                  ),
                ),
            ],
          ),
          if (trace != null && trace.isNotEmpty) ...[
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.only(left: 26),
              child: SubagentTraceExpander(
                trace: trace,
                color: cs.onSurface.withOpacity(0.65),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// file_view_image Stage 1: small rounded thumbnail on the collapsed tool
/// card row (UI-only). Loading and decode failures degrade to a quiet icon.
class _ToolImageThumb extends StatelessWidget {
  const _ToolImageThumb({required this.path, required this.color});

  final String path;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        width: 32,
        height: 32,
        child: Image.file(
          File(path),
          fit: BoxFit.cover,
          cacheWidth: 128,
          errorBuilder: (_, _, _) => ColoredBox(
            color: color.withOpacity(0.08),
            child: Icon(Lucide.ImageOff, size: 14, color: color),
          ),
        ),
      ),
    );
  }
}

/// Small pill showing the search provider that served a `search_web` result
/// (multi-provider dispatch trace, UI-only).
class _SearchProviderBadge extends StatelessWidget {
  const _SearchProviderBadge({required this.name, required this.color});

  final String name;

  /// Chip color — matches the tool card's text color (light gray) so the
  /// badge blends with the card instead of standing out in the theme
  /// primary color. Rendered at whisper-level alpha so the whole tool card
  /// recedes and visual focus stays on the answer content.
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: color.withOpacity(0.06),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        name,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w500,
          color: color.withOpacity(0.7),
        ),
      ),
    );
  }
}

// Data for a reasoning segment (for mixed display)
//
// 2026-10-05: the per-segment start/finish times are gone — the elapsed timer
// is rendered once on the process group header, from the message-level
// reasoning span. The segment still carries its own [loading] verdict, fold
// state and tool anchor.
class ReasoningSegment {
  final String text;
  final bool expanded;
  final bool loading;
  final VoidCallback? onToggle;
  // Index of the first tool call that occurs after this segment starts.
  final int toolStartIndex;

  const ReasoningSegment({
    required this.text,
    required this.expanded,
    required this.loading,
    this.onToggle,
    this.toolStartIndex = 0,
  });
}

/// Legacy log-only tool name (P1-5 workspace snapshots, removed 2026-09-10).
/// Old conversations may still persist `workspace_snapshot` events; the
/// timeline renders nothing for them.
const String _legacyWorkspaceSnapshotToolName = 'workspace_snapshot';

/// One static row for a `/skill`-invoked skill — the user-invoked counterpart
/// of the autonomous `skill` tool card. The `/skill` path resolves at message
/// assembly (no tool event exists), so the assistant side renders this
/// read-only row from the preceding user message instead. Same visual
/// language as the collapsed `_ToolCallItem` row, deliberately without
/// interaction.
class _UserSkillLoadRow extends StatelessWidget {
  const _UserSkillLoadRow({required this.skillName});

  final String skillName;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = cardTextColor(isDark);
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: Center(
              child: Icon(Lucide.WandSparkles, size: 18, color: color),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              l10n.chatMessageWidgetSkillLoad(skillName),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.normal,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Whether [part] is a `write_todos` part that actually advanced the plan:
/// not pending/interrupted/denied and not a `tool_error` result. Shared by the
/// message list (which card is newest) and the plan card (which card opens).
bool isSuccessfulTodoToolPart(ToolUIPart part) {
  if (part.toolName != todoToolName) return false;
  if (part.status == kPartStatusPending ||
      part.status == kPartStatusInterrupted ||
      part.status == kPartStatusDenied) {
    return false;
  }
  return !isTodoToolErrorContent(part.content);
}

@visibleForTesting
Widget buildToolCallItemForTest({required ToolUIPart part}) =>
    _ToolCallItem(part: part);

class _ToolCallItem extends StatelessWidget {
  const _ToolCallItem({
    required this.part,
    this.assistantMessageId,
    this.modelId,
    this.providerId,
    this.isLatestPlan = true,
    this.onSubmitAskUserAnswer,
    this.onResolveApproval,
    this.onToolDetailLoaded,
    this.onContinueSubagent,
    this.onRegenerate,
  });
  final ToolUIPart part;

  /// Owning assistant message model/provider, used for the static
  /// "model cannot receive images" badge when no runtime status exists.
  final String? modelId;
  final String? providerId;

  /// Owning assistant message id — used by the P1-3 ask_user card to
  /// resume generation after the user answers.
  final String? assistantMessageId;

  /// Whether this is the newest plan card on the active branch (Phase 3-3).
  final bool isLatestPlan;

  /// P1-3: submit an ask_user answer (resumes generation).
  final void Function(
    String assistantMessageId,
    String toolCallId,
    Map<String, dynamic> answerPayload,
  )?
  onSubmitAskUserAnswer;

  /// P1-1: resolve an approval-pending call (approve/deny, resumes).
  final Future<void> Function(
    String assistantMessageId,
    String toolCallId, {
    required bool approve,
  })?
  onResolveApproval;

  /// Writes a lazily loaded tool detail back into the in-memory timeline part
  /// so reopening the same card does not query SQLite again.
  final void Function(
    String assistantMessageId,
    String toolCallId,
    Map<String, dynamic> detail,
  )?
  onToolDetailLoaded;

  /// Direct @profile result card: Continue reuses the helper session.
  final void Function(String profileId, String sessionId)? onContinueSubagent;

  /// Re-run the whole assistant reply (Select model card → Retry).
  final VoidCallback? onRegenerate;

  /// Runtime status wins (it records the last actual send). When absent, a
  /// static check covers old conversations and the moments before the first
  /// status chunk arrives. Unknown model/provider stays badge-free rather than
  /// guessing.
  ToolImageSendState? _imageSendState(
    SettingsProvider settings, {
    Map<String, dynamic>? imageSend,
  }) {
    // `generate_image` results are shown inline in the assistant bubble and
    // are intentionally not auto-attached to the next model round; a send
    // badge would describe an attachment that no longer happens.
    if (part.toolName == 'generate_image') return null;
    final runtime = ToolImageSendStatus.tryParseState(
      (imageSend ?? part.imageSend)?['state']?.toString(),
    );
    if (runtime != null) return runtime;
    final hasImage = (part.imagePath ?? '').trim().isNotEmpty;
    if (!hasImage) return null;
    final mid = (modelId ?? '').trim();
    final pid = (providerId ?? '').trim();
    bool? supportsImages;
    if (settings.sendToolImages && mid.isNotEmpty && pid.isNotEmpty) {
      final cfg = settings.getProviderConfig(pid).forModelProtocol(mid);
      supportsImages = ModelRegistry.effectiveForModel(
        cfg,
        mid,
      ).input.contains(Modality.image);
    }
    return staticToolImageSendState(
      hasImage: hasImage,
      sendToolImages: settings.sendToolImages,
      modelSupportsImages: supportsImages,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardTextColor = isDark
        ? const Color(0xFF9E9EA4)
        : const Color(0xFF7E7F83);
    final l10n = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsProvider>();
    final imageSendState = _imageSendState(settings);
    final imageSendReason =
        imageSendState == null || imageSendState == ToolImageSendState.attached
        ? null
        : toolImageSendReason(l10n, imageSendState);

    // A helper's generated-image extras win over the browser screenshot for
    // the card thumbnail; `generate_image` renders in the assistant bubble
    // instead and keeps only the neutral source-count line (never the prompt
    // or an "Edit image" rename).
    final generatedImagePath = (part.generatedImagePath ?? '').trim();
    final cardImagePath = generatedImagePath.isNotEmpty
        ? generatedImagePath
        : (part.imagePath ?? '').trim();
    final imageSourceCount = part.toolName == 'generate_image'
        ? _imageSourceCountOf(part)
        : 0;

    // `generate_image` returned an actionable setup error: show a dedicated
    // card with a Select model CTA instead of the generic tool row.
    final imageFilter = _imageModelActionFilter(part);
    if (imageFilter != null) {
      return _ImageModelActionCard(
        part: part,
        filter: imageFilter,
        onRetry: onRegenerate,
      );
    }

    // User-initiated `@profile` delegation: a dedicated card, not the generic
    // model tool row. The final answer follows as the assistant's content.
    if (part.toolName == delegateSubagentToolName) {
      return DelegatedSubagentCard(
        part: part,
        onContinueSubagent: onContinueSubagent,
      );
    }

    // P1-3: cowork tools render as dedicated interactive cards instead of the
    // generic tool row (plan card / ask_user answer card).
    if (part.toolName == todoToolName) {
      return TodoPlanCard(
        arguments: part.arguments,
        content: part.content,
        loading: part.loading,
        status: part.status,
        contentLoaded: part.contentLoaded,
        isLatestPlan: isLatestPlan,
      );
    }
    if (part.toolName == askUserToolName) {
      final submit = onSubmitAskUserAnswer;
      final canResume = assistantMessageId != null && submit != null;
      return AskUserCard(
        arguments: part.arguments,
        content: part.content,
        onAnswer: canResume
            ? (payload) => submit!(assistantMessageId!, part.id, payload)
            : null,
      );
    }

    // Legacy (P1-5 removed 2026-09-10): old conversations may still contain
    // `workspace_snapshot` log-only events — render nothing for them.
    if (part.toolName == _legacyWorkspaceSnapshotToolName) {
      return const SizedBox.shrink();
    }

    // P1-1: approval-pending card — Approve / Deny row rendered from the
    // approval_required tool-event content.
    final approval = _approvalStateOf(part);
    if (approval != null) {
      return ApprovalToolCard(
        part: part,
        approval: approval,
        canResume: assistantMessageId != null && onResolveApproval != null,
        executing: part.approvalExecuting,
        onApprove: () =>
            onResolveApproval!(assistantMessageId!, part.id, approve: true),
        onDeny: () =>
            onResolveApproval!(assistantMessageId!, part.id, approve: false),
      );
    }

    final subagentTraceSummary = part.toolName == spawnSubagentToolName
        ? formatSubagentTraceSummary(
            l10n,
            part.subagentTrace ?? const <String, dynamic>{},
            profiles: _safeSubagentProfiles(settings),
            arguments: part.arguments,
          )
        : '';

    return IosCardPress(
      borderRadius: BorderRadius.circular(10),
      baseColor: Colors.transparent,
      pressedScale: 1.0,
      duration: const Duration(milliseconds: 260),
      onTap: () => _showDetail(context),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          part.loading
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(cardTextColor),
                  ),
                )
              : SizedBox(
                  width: 18,
                  height: 18,
                  child: Center(
                    child: Icon(
                      toolIcon(part.toolName),
                      size: 18,
                      color: cardTextColor,
                    ),
                  ),
                ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        toolDisplayName(l10n, part.toolName),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.normal,
                          color: cardTextColor,
                        ),
                      ),
                    ),
                    // Multi-provider dispatch trace: which provider actually
                    // served this search (UI-only, never in LLM context).
                    if (part.toolName == 'search_web' &&
                        (part.searchProvider ?? '').isNotEmpty) ...[
                      const SizedBox(width: 6),
                      _SearchProviderBadge(
                        name: part.searchProvider!,
                        color: cardTextColor,
                      ),
                    ],
                    if (part.toolName == 'web_fetch' &&
                        (part.webFetchSource ?? '').isNotEmpty) ...[
                      const SizedBox(width: 6),
                      _SearchProviderBadge(
                        name: part.webFetchSource!,
                        color: cardTextColor,
                      ),
                    ],
                    // P1-1 tail: full added/removed totals from the
                    // post-execution unified diff (never the truncated view).
                    if (part.diffAdded != null || part.diffRemoved != null) ...[
                      const SizedBox(width: 6),
                      Text(
                        '+${part.diffAdded ?? 0} −${part.diffRemoved ?? 0}',
                        style: TextStyle(fontSize: 11, color: cardTextColor),
                      ),
                    ],
                  ],
                ),
                if (imageSourceCount > 0) ...[
                  const SizedBox(height: 2),
                  Text(
                    l10n.imageToolSourceCount(imageSourceCount),
                    style: TextStyle(
                      fontSize: 11,
                      color: cardTextColor.withOpacity(0.75),
                    ),
                  ),
                ],
                if (imageSendReason != null) ...[
                  const SizedBox(height: 2),
                  ToolImageSendBadge(
                    title: l10n.chatMessageWidgetToolImageNotSent,
                    reason: imageSendReason,
                    color: cardTextColor,
                  ),
                ],
                // P1-2: helper trace — one summary line plus an expandable
                // per-tool list. Restored cards get it from persisted extras.
                if (part.toolName == spawnSubagentToolName &&
                    (subagentTraceSummary.isNotEmpty ||
                        (part.subagentTrace?.isNotEmpty ?? false))) ...[
                  if (subagentTraceSummary.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subagentTraceSummary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: cardTextColor.withOpacity(0.75),
                      ),
                    ),
                  ],
                  if (part.subagentTrace?.isNotEmpty ?? false)
                    SubagentTraceExpander(
                      trace: part.subagentTrace!,
                      color: cardTextColor,
                    ),
                ],
                if (part.toolName == 'shell_run' && part.loading)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: ShellLiveTail(
                      toolCallId: part.id,
                      color: cardTextColor,
                    ),
                  ),
                if (part.toolName == 'search_web' &&
                    (part.searchFallbackFrom ?? '').isNotEmpty &&
                    (part.searchProvider ?? '').isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    l10n.chatMessageWidgetSearchSwitchedFromTo(
                      part.searchFallbackFrom!,
                      part.searchProvider!,
                    ),
                    style: TextStyle(
                      fontSize: 11,
                      color: cardTextColor.withOpacity(0.75),
                    ),
                  ),
                ],
                if (part.toolName != 'generate_image' &&
                    part.toolName != 'file_view_image' &&
                    cardImagePath.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ToolImageThumb(
                        path: cardImagePath,
                        color: cardTextColor,
                      ),
                      if ((part.generatedImageCount ?? 0) > 1) ...[
                        const SizedBox(width: 6),
                        Text(
                          '+${(part.generatedImageCount ?? 1) - 1}',
                          style: TextStyle(
                            fontSize: 11,
                            color: cardTextColor.withOpacity(0.75),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
                if (part.status == kPartStatusInterrupted) ...[
                  const SizedBox(height: 2),
                  Text(
                    l10n.generationInterrupted,
                    style: TextStyle(
                      fontSize: 11,
                      color: cardTextColor.withOpacity(0.7),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// P1-2: trace section for the detail dialog / sheet.
  Widget _buildSubagentTraceSection(
    BuildContext context,
    Map<String, dynamic> trace,
  ) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final items = trace['items'] is List ? trace['items'] as List : const [];
    final running = (trace['running'] ?? '').toString();
    final more = trace['more'] is num ? (trace['more'] as num).toInt() : 0;
    final hasContent = items.isNotEmpty || running.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.subagentTraceTitle,
          style: TextStyle(fontSize: 12, color: cs.onSurface.withOpacity(0.6)),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.white10
                : const Color(0xFFF7F7F9),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: cs.outlineVariant.withOpacity(0.2)),
          ),
          child: !hasContent
              ? Text(
                  l10n.subagentTraceEmpty,
                  style: const TextStyle(fontSize: 12),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final item in items)
                      if (item is Map)
                        _SubagentTraceToolRow(
                          tool: (item['t'] ?? 'tool').toString(),
                          durationMs: item['ms'] is num
                              ? (item['ms'] as num).toInt()
                              : 0,
                          resultChars: item['chars'] is num
                              ? (item['chars'] as num).toInt()
                              : 0,
                          color: cs.onSurface.withOpacity(0.65),
                        ),
                    if (running.isNotEmpty)
                      _SubagentTraceToolRow(
                        tool: running,
                        color: cs.onSurface.withOpacity(0.65),
                        running: true,
                      ),
                    if (more > 0)
                      Text(
                        l10n.subagentTraceMore(more.toString()),
                        style: TextStyle(
                          fontSize: 11,
                          color: cs.onSurface.withOpacity(0.55),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  /// file_view_image Stage 1: image preview inside the detail dialog/sheet.
  /// The path comes from UI-only extras; a missing or unreadable file falls
  /// back to a quiet placeholder instead of breaking the dialog.
  Widget _buildToolImagePreview(BuildContext context, String path) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        constraints: const BoxConstraints(maxHeight: 320),
        width: double.infinity,
        color: isDark ? Colors.white10 : const Color(0xFFF7F7F9),
        child: Image.file(
          File(path),
          fit: BoxFit.contain,
          cacheWidth: 1200,
          errorBuilder: (_, _, _) => Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Lucide.ImageOff, size: 14, color: cs.outline),
                const SizedBox(width: 6),
                Text(
                  p.basename(path),
                  style: TextStyle(fontSize: 12, color: cs.outline),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Lower-key explanation shown in the detail dialog when the image was not
  /// sent to the model. The collapsed card keeps only the compact pill.
  Widget _buildToolImageSendNotice(BuildContext context, String reason) {
    final color = cardTextColor(
      Theme.of(context).brightness == Brightness.dark,
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.15)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Lucide.ImageOff, size: 14, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(reason, style: TextStyle(fontSize: 12, color: color)),
          ),
        ],
      ),
    );
  }

  /// P1-1: parse the approval protocol content on this tool part. Returns
  /// the parsed payload when the call is awaiting (or recorded) approval.
  Map<String, dynamic>? _approvalStateOf(ToolUIPart part) {
    final parsed = parseApprovalContent(part.content);
    if (parsed != null) return parsed;
    return null;
  }

  Future<void> _showDetail(BuildContext context) async {
    // Lazy detail (§9.5): a restored completed part starts with no body. Load
    // exactly this row before opening the dialog; live/eager parts skip the
    // query.
    final l10n = AppLocalizations.of(context)!;
    var arguments = part.arguments;
    var content = part.content;
    var diffText = part.diffText ?? '';
    var imagePath = part.imagePath;
    var imageSend = part.imageSend;
    // Restored parts start without a body; live parts already carry content,
    // but the rendered diff is only persisted in metadata, so a file-tool
    // detail is fetched when the diff is still missing.
    final needsDetail =
        !part.contentLoaded ||
        (part.toolName.startsWith('file_') &&
            diffText.isEmpty &&
            (part.diffAdded != null || part.diffRemoved != null) &&
            (assistantMessageId ?? '').isNotEmpty &&
            part.id.isNotEmpty);
    if (needsDetail) {
      final messageId = assistantMessageId ?? '';
      if (messageId.isNotEmpty && part.id.isNotEmpty) {
        try {
          final detail = await context.read<ChatService>().loadToolEventDetail(
            assistantMessageId: messageId,
            toolCallId: part.id,
          );
          if (detail != null) {
            final loaded = part.withLoadedDetail(detail);
            arguments = loaded.arguments;
            content = loaded.content;
            diffText = loaded.diffText ?? '';
            imagePath = loaded.imagePath;
            imageSend = loaded.imageSend;
            // Cache the loaded detail on the timeline part so the next expand
            // (and the search-citation card) does not hit SQLite again. Safe
            // after this widget is disposed: the callback only mutates the
            // timeline controller, unlike the dialog/snackbar paths below.
            onToolDetailLoaded?.call(messageId, part.id, detail);
          }
        } catch (_) {
          if (!context.mounted) return;
          showAppSnackBar(
            context,
            message: l10n.chatMessageWidgetLoadResultFailed,
            type: NotificationType.error,
          );
          return;
        }
      }
      if (!context.mounted) return;
    }

    // Recompute after the lazy detail load refreshed imageSend.
    final imageSendState = _imageSendState(
      context.read<SettingsProvider>(),
      imageSend: imageSend,
    );
    final imageSendReason =
        imageSendState == null || imageSendState == ToolImageSendState.attached
        ? null
        : toolImageSendReason(l10n, imageSendState);

    final cs = Theme.of(context).colorScheme;
    final argsPretty = const JsonEncoder.withIndent('  ').convert(arguments);
    final resultText = (content ?? '').isNotEmpty
        ? content!
        : part.status == kPartStatusInterrupted
        ? l10n.generationInterrupted
        : l10n.chatMessageWidgetNoResultYet;

    final bool isDesktop =
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux;

    if (isDesktop) {
      showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (ctx) {
          return Dialog(
            elevation: 12,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 24,
              vertical: 24,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: 360,
                maxWidth: 560,
                maxHeight: 560,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Material(
                  color: cs.surface,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                        child: Row(
                          children: [
                            Icon(
                              toolIcon(part.toolName),
                              size: 18,
                              color: cs.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                toolDisplayName(l10n, part.toolName),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Tooltip(
                              message: l10n.mcpPageClose,
                              child: IconButton(
                                icon: Icon(
                                  Lucide.X,
                                  size: 18,
                                  color: cs.onSurface.withOpacity(0.75),
                                ),
                                onPressed: () => Navigator.of(ctx).maybePop(),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      // Body
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          child: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (diffText.trim().isNotEmpty)
                                  _buildToolDiffSection(context, diffText),
                                if (part.subagentTrace?.isNotEmpty ??
                                    false) ...[
                                  _buildSubagentTraceSection(
                                    context,
                                    part.subagentTrace!,
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                if (imageSendReason != null) ...[
                                  _buildToolImageSendNotice(
                                    context,
                                    imageSendReason,
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                if ((imagePath ?? '').trim().isNotEmpty) ...[
                                  _buildToolImagePreview(context, imagePath!),
                                  const SizedBox(height: 12),
                                ],
                                Text(
                                  l10n.chatMessageWidgetArguments,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: cs.onSurface.withOpacity(0.6),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color:
                                        Theme.of(context).brightness ==
                                            Brightness.dark
                                        ? Colors.white10
                                        : const Color(0xFFF7F7F9),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: cs.outlineVariant.withOpacity(0.2),
                                    ),
                                  ),
                                  child: SelectableText(
                                    argsPretty,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  l10n.chatMessageWidgetResult,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: cs.onSurface.withOpacity(0.6),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color:
                                        Theme.of(context).brightness ==
                                            Brightness.dark
                                        ? Colors.white10
                                        : const Color(0xFFF7F7F9),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: cs.outlineVariant.withOpacity(0.2),
                                    ),
                                  ),
                                  child: SelectableText(
                                    resultText,
                                    style: const TextStyle(fontSize: 12),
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
              ),
            ),
          );
        },
      );
      return;
    }

    // Mobile: bottom sheet remains
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        final bottomInset = MediaQuery.viewInsetsOf(ctx).bottom;
        return SafeArea(
          child: FractionallySizedBox(
            heightFactor: 0.6,
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, bottomInset + 20),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          toolIcon(part.toolName),
                          size: 18,
                          color: cs.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            toolDisplayName(l10n, part.toolName),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (diffText.trim().isNotEmpty)
                      _buildToolDiffSection(context, diffText),
                    if (part.subagentTrace?.isNotEmpty ?? false) ...[
                      _buildSubagentTraceSection(context, part.subagentTrace!),
                      const SizedBox(height: 12),
                    ],
                    if (imageSendReason != null) ...[
                      _buildToolImageSendNotice(context, imageSendReason),
                      const SizedBox(height: 12),
                    ],
                    if ((imagePath ?? '').trim().isNotEmpty) ...[
                      _buildToolImagePreview(context, imagePath!),
                      const SizedBox(height: 12),
                    ],
                    Text(
                      l10n.chatMessageWidgetArguments,
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurface.withOpacity(0.6),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.white10
                            : const Color(0xFFF7F7F9),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: cs.outlineVariant.withOpacity(0.2),
                        ),
                      ),
                      child: SelectableText(
                        argsPretty,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      l10n.chatMessageWidgetResult,
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurface.withOpacity(0.6),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.white10
                            : const Color(0xFFF7F7F9),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: cs.outlineVariant.withOpacity(0.2),
                        ),
                      ),
                      child: SelectableText(
                        resultText,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SourcesList extends StatelessWidget {
  const _SourcesList({required this.items});
  final List<Map<String, dynamic>> items;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    if (items.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant.withOpacity(0.2)),
      ),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              l10n.chatMessageWidgetCitationsTitle(items.length),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: cs.onSurface.withOpacity(0.75),
              ),
            ),
          ),
          for (int i = 0; i < items.length; i++)
            _SourceRow(
              index: (items[i]['index'] ?? (i + 1)).toString(),
              title: (items[i]['title'] ?? '').toString(),
              url: (items[i]['url'] ?? '').toString(),
            ),
        ],
      ),
    );
  }
}

class _CitationsSheet extends StatefulWidget {
  const _CitationsSheet({required this.items, required this.maxHeight});

  final List<Map<String, dynamic>> items;
  final double maxHeight;

  @override
  State<_CitationsSheet> createState() => _CitationsSheetState();
}

class _CitationsSheetState extends State<_CitationsSheet>
    with SingleTickerProviderStateMixin {
  static const double _minSize = 0.5;
  static const double _restSize = 0.6;
  static const double _maxSize = 0.9;
  static const double _expandThreshold = (_restSize + _maxSize) / 2;
  static const double _flingVelocity = 700;

  late final AnimationController _sizeController = AnimationController(
    vsync: this,
    value: _restSize,
    duration: const Duration(milliseconds: 180),
  );
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _sizeController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _handleDragStart(DragStartDetails details) {
    _sizeController.stop();
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    final availableHeight = widget.maxHeight;
    if (availableHeight <= 0) return;
    final delta = details.primaryDelta ?? 0;
    final next = _sizeController.value - delta / availableHeight;
    _sizeController.value = next.clamp(_minSize, _maxSize);
  }

  void _handleDragEnd(DragEndDetails details) {
    final velocity = details.velocity.pixelsPerSecond.dy;
    final size = _sizeController.value;
    if (velocity > _flingVelocity && size <= _restSize + 0.001) {
      Navigator.of(context).maybePop();
      return;
    }
    final double target;
    if (velocity > _flingVelocity) {
      target = _restSize;
    } else if (velocity < -_flingVelocity) {
      target = _maxSize;
    } else if (size < _restSize) {
      if (size <= _minSize + 0.001) {
        Navigator.of(context).maybePop();
        return;
      }
      target = _restSize;
    } else {
      target = size >= _expandThreshold ? _maxSize : _restSize;
    }
    _sizeController.animateTo(target, curve: Curves.easeOutCubic);
  }

  void _handleDragCancel() {
    final size = _sizeController.value;
    final double target;
    if (size <= _restSize) {
      target = _restSize;
    } else {
      target = size >= _expandThreshold ? _maxSize : _restSize;
    }
    _sizeController.animateTo(target, curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final items = widget.items;

    return AnimatedBuilder(
      animation: _sizeController,
      builder: (context, child) => SizedBox(
        height: widget.maxHeight * _sizeController.value,
        width: double.infinity,
        child: child,
      ),
      child: SafeArea(
        top: false,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragStart: _handleDragStart,
          onVerticalDragUpdate: _handleDragUpdate,
          onVerticalDragEnd: _handleDragEnd,
          onVerticalDragCancel: _handleDragCancel,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: cs.onSurface.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Lucide.BookOpen, size: 18, color: cs.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.chatMessageWidgetCitationsTitle(items.length),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: Scrollbar(
                    controller: _scrollController,
                    child: SingleChildScrollView(
                      controller: _scrollController,
                      primary: false,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (int i = 0; i < items.length; i++)
                              _SourceRow(
                                index: (items[i]['index'] ?? (i + 1))
                                    .toString(),
                                title: (items[i]['title'] ?? '').toString(),
                                url: (items[i]['url'] ?? '').toString(),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SourceRow extends StatelessWidget {
  const _SourceRow({
    required this.index,
    required this.title,
    required this.url,
  });
  final String index;
  final String title;
  final String url;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final domain = _tryNormalizeExternalUri(url)?.host ?? url;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: IosCardPress(
        onTap: () async {
          try {
            final uri = _tryNormalizeExternalUri(url);
            if (uri != null) {
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            }
          } catch (_) {}
        },
        borderRadius: BorderRadius.circular(12),
        baseColor: isDark
            ? cs.surfaceContainerHigh.withValues(alpha: 0.5)
            : cs.surfaceContainer,
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.1)
              : Colors.black.withValues(alpha: 0.05),
          width: 0.5,
        ),
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: _SourceFavicon(domain: domain),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title.isNotEmpty ? title : url,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      height: 1.3,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: cs.onSurface.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          index,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: cs.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          domain,
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurface.withValues(alpha: 0.5),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SourcesSummaryCard extends StatelessWidget {
  const _SourcesSummaryCard({
    required this.count,
    required this.items,
    required this.onTap,
  });

  final int count;
  final List<Map<String, dynamic>> items;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final label = l10n.chatMessageWidgetCitationsCount(count);
    final isDark = theme.brightness == Brightness.dark;

    return IosCardPress(
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: isDark
            ? Colors.white.withOpacity(0.16)
            : Colors.black.withOpacity(0.10),
        width: 0.8,
      ),
      baseColor: Colors.transparent,
      pressedScale: 1.0,
      duration: const Duration(milliseconds: 260),
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 18),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _SourceFaviconStack(items: items),
            const SizedBox(width: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.clip,
              style: TextStyle(
                fontSize: 12,
                height: 1,
                fontWeight: FontWeight.w600,
                color: cs.onSurface.withOpacity(isDark ? 0.90 : 0.86),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SourceFaviconStack extends StatelessWidget {
  const _SourceFaviconStack({required this.items});

  final List<Map<String, dynamic>> items;

  static const double _iconSize = 16;
  static const double _slotSize = 18;
  static const double _overlapStep = 11;
  static const int _maxIcons = 3;

  @override
  Widget build(BuildContext context) {
    final domains = _domains();
    if (domains.isEmpty) {
      return const _SourceFaviconFallback(size: _slotSize);
    }

    return SizedBox(
      width: _slotSize + (domains.length - 1) * _overlapStep,
      height: _slotSize,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < domains.length; i++)
            PositionedDirectional(
              start: i * _overlapStep,
              top: 1,
              child: _SourceFavicon(domain: domains[i]),
            ),
        ],
      ),
    );
  }

  List<String> _domains() {
    final seen = <String>{};
    final domains = <String>[];
    for (final item in items) {
      final url = (item['url'] ?? '').toString();
      final host = _tryNormalizeExternalUri(url)?.host ?? '';
      if (host.isEmpty || !seen.add(host)) {
        continue;
      }
      domains.add(host);
      if (domains.length == _maxIcons) {
        break;
      }
    }
    return domains;
  }
}

class _SourceFavicon extends StatelessWidget {
  const _SourceFavicon({required this.domain});

  final String domain;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final borderColor = isDark ? Colors.black.withOpacity(0.40) : Colors.white;

    return Container(
      width: _SourceFaviconStack._iconSize,
      height: _SourceFaviconStack._iconSize,
      decoration: BoxDecoration(
        color: isDark ? cs.surfaceContainerHigh : cs.surface,
        shape: BoxShape.circle,
        border: Border.all(color: borderColor, width: 0.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.network(
        'https://favicone.com/$domain',
        width: _SourceFaviconStack._iconSize,
        height: _SourceFaviconStack._iconSize,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) =>
            const _SourceFaviconFallback(size: _SourceFaviconStack._iconSize),
      ),
    );
  }
}

class _SourceFaviconFallback extends StatelessWidget {
  const _SourceFaviconFallback({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      width: size,
      height: size,
      child: Icon(
        Lucide.Globe,
        size: size * 0.72,
        color: cs.onSurface.withOpacity(0.52),
      ),
    );
  }
}

/// Context menu for reasoning text selection with "Select All" and "Copy".
class _TextContextMenu extends StatelessWidget {
  const _TextContextMenu({required this.state});
  final SelectableRegionState state;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context)!;
    return AdaptiveTextSelectionToolbar.buttonItems(
      anchors: state.contextMenuAnchors,
      buttonItems: [
        ContextMenuButtonItem(
          type: ContextMenuButtonType.selectAll,
          onPressed: () {
            state.selectAll();
          },
        ),
        ContextMenuButtonItem(
          type: ContextMenuButtonType.copy,
          onPressed: () {
            state.copySelection(SelectionChangedCause.toolbar);
          },
        ),
      ],
    );
  }
}

class _ReasoningSection extends StatefulWidget {
  const _ReasoningSection({
    required this.text,
    required this.expanded,
    required this.loading,
    required this.isParentStreaming,
    this.onToggle,
  });

  final String text;
  final bool expanded;
  final bool loading;
  final bool isParentStreaming;
  final VoidCallback? onToggle;

  @override
  State<_ReasoningSection> createState() => _ReasoningSectionState();
}

class _ReasoningSectionState extends State<_ReasoningSection> {
  // 2026-10-05: the elapsed timer moved up to the process group header (one
  // timer per message instead of one per thinking block), so this card keeps
  // only its own fold state and the streaming auto-scroll.
  final ScrollController _scroll = ScrollController();
  bool _hasOverflow = false;

  String _sanitize(String s) {
    return s.replaceAll('\r', '').trim();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkOverflow();
      if (widget.loading && _scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  @override
  void didUpdateWidget(covariant _ReasoningSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.loading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkOverflow());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _checkOverflow() {
    if (!_scroll.hasClients) return;
    final over = _scroll.position.maxScrollExtent > 0.5;
    if (over != _hasOverflow && mounted) setState(() => _hasOverflow = over);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsProvider>();
    final loading = widget.loading;
    final cardTextColor = isDark
        ? const Color(0xFF9E9EA4)
        : const Color(0xFF7E7F83);

    final curve = const Cubic(0.2, 0.8, 0.2, 1);

    // Build a compact header with optional scrolling preview when loading
    Widget header = IosCardPress(
      borderRadius: BorderRadius.circular(10),
      baseColor: Colors.transparent,
      pressedScale: 1.0,
      duration: const Duration(milliseconds: 220),
      onTap: widget.onToggle,
      padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 0),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Row(
          children: [
            SvgPicture.asset(
              'assets/icons/deepthink.svg',
              width: 18,
              height: 18,
              colorFilter: ColorFilter.mode(cardTextColor, BlendMode.srcIn),
            ),
            const SizedBox(width: 8),
            _Shimmer(
              enabled: loading,
              child: Text(
                l10n.chatMessageWidgetDeepThinking,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.normal,
                  color: cardTextColor,
                ),
              ),
            ),
            // No per-card timer (2026-10-05): the group header carries the one
            // elapsed timer for the whole process. No header marquee either;
            // the content area scrolls while loading.
            const Spacer(),
            AnimatedRotation(
              turns: widget.expanded ? 0.25 : 0.0, // right -> down
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeInOutCubic,
              child: Icon(Lucide.ChevronRight, size: 18, color: cardTextColor),
            ),
          ],
        ),
      ),
    );

    // 抽公共样式，继承当前 DefaultTextStyle（从而继承正确的颜色）
    final TextStyle baseStyle = DefaultTextStyle.of(context).style
        .copyWith(fontSize: 12.5, height: 1.32, color: cardTextColor);

    const StrutStyle baseStrut = StrutStyle(
      forceStrutHeight: true,
      fontSize: 12.5,
      height: 1.32,
      leading: 0,
    );

    const TextHeightBehavior baseTHB = TextHeightBehavior(
      applyHeightToFirstAscent: false,
      applyHeightToLastDescent: false,
      leadingDistribution: TextLeadingDistribution.proportional,
    );

    final bool isLoading = loading;
    final display = _sanitize(widget.text);

    // 未加载：不要再指定 color: fg，让它继承和"加载中"相同的颜色
    Widget _reasoningContent(String text) {
      if (settings.enableReasoningMarkdown) {
        final contentWidget = RepaintBoundary(
          child: MarkdownWithCodeHighlight(
            text: text.isNotEmpty ? text : '…',
            baseStyle: baseStyle,
            isStreaming: widget.loading || widget.isParentStreaming,
          ),
        );
        return (widget.loading || widget.isParentStreaming)
            ? contentWidget
            : SelectionArea(
                contextMenuBuilder: (context, selectableRegionState) {
                  return _TextContextMenu(state: selectableRegionState);
                },
                child: contentWidget,
              );
      }
      final contentWidget = Text(
        text.isNotEmpty ? text : '…',
        style: baseStyle,
        strutStyle: baseStrut,
        textHeightBehavior: baseTHB,
      );
      return (widget.loading || widget.isParentStreaming)
          ? contentWidget
          : SelectionArea(
              contextMenuBuilder: (context, selectableRegionState) {
                return _TextContextMenu(state: selectableRegionState);
              },
              child: contentWidget,
            );
    }

    Widget body = Padding(
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 4),
      child: _reasoningContent(display),
    );

    if (isLoading && !widget.expanded) {
      body = Padding(
        padding: const EdgeInsets.fromLTRB(4, 2, 4, 4),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 80),
          child: _hasOverflow
              ? ShaderMask(
                  shaderCallback: (rect) {
                    final h = rect.height;
                    const double topFade = 12.0;
                    const double bottomFade = 28.0;
                    final double sTop = (topFade / h).clamp(0.0, 1.0);
                    final double sBot = (1.0 - bottomFade / h).clamp(0.0, 1.0);
                    return LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: const [
                        Color(0x00FFFFFF),
                        Color(0xFFFFFFFF),
                        Color(0xFFFFFFFF),
                        Color(0x00FFFFFF),
                      ],
                      stops: [0.0, sTop, sBot, 1.0],
                    ).createShader(rect);
                  },
                  blendMode: BlendMode.dstIn,
                  child: NotificationListener<ScrollUpdateNotification>(
                    onNotification: (_) {
                      WidgetsBinding.instance.addPostFrameCallback(
                        (_) => _checkOverflow(),
                      );
                      return false;
                    },
                    child: SingleChildScrollView(
                      controller: _scroll,
                      physics: const BouncingScrollPhysics(),
                      child: _reasoningContent(display),
                    ),
                  ),
                )
              : SingleChildScrollView(
                  controller: _scroll,
                  physics: const NeverScrollableScrollPhysics(),
                  child: _reasoningContent(display),
                ),
        ),
      );
    }

    // Enable long-press text selection in reasoning body
    // body = SelectionArea(child: body);

    return AnimatedSize(
      duration: const Duration(milliseconds: 300),
      curve: curve,
      alignment: Alignment.topCenter,
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(color: Colors.transparent),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [header, if (widget.expanded || isLoading) body],
          ),
        ),
      ),
    );
  }
}

// Lightweight shimmer effect without external dependency
class _Shimmer extends StatefulWidget {
  final Widget child;
  final bool enabled;
  const _Shimmer({required this.child, this.enabled = false});

  @override
  State<_Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<_Shimmer> with TickerProviderStateMixin {
  late AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    if (widget.enabled) _c.repeat();
  }

  @override
  void didUpdateWidget(covariant _Shimmer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled && !_c.isAnimating) _c.repeat();
    if (!widget.enabled && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = _c.value; // 0..1
        return ShaderMask(
          shaderCallback: (rect) {
            final width = rect.width;
            final gradientWidth = width * 0.4;
            final dx = (width + gradientWidth) * t - gradientWidth;
            final shaderRect = Rect.fromLTWH(
              -dx,
              0,
              width + gradientWidth * 2,
              rect.height,
            );
            return LinearGradient(
              colors: [
                Colors.white.withOpacity(0.0),
                Colors.white.withOpacity(0.35),
                Colors.white.withOpacity(0.0),
              ],
              stops: const [0.0, 0.5, 1.0],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ).createShader(shaderRect);
          },
          blendMode: BlendMode.srcATop,
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

// Simple marquee that bounces horizontally if text exceeds maxWidth
// (kept: still referenced by non-chat surfaces).
class _Marquee extends StatefulWidget {
  final String text;
  final TextStyle style;
  final double maxWidth;
  final Duration duration;
  const _Marquee({
    required this.text,
    required this.style,
    this.maxWidth = 160,
    this.duration = const Duration(milliseconds: 3000),
  });

  @override
  State<_Marquee> createState() => _MarqueeState();
}

class _MarqueeState extends State<_Marquee>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.duration,
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _measure(String text, TextStyle style) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      maxLines: 1,
      textDirection: ui.TextDirection.ltr,
      textScaleFactor: MediaQuery.textScaleFactorOf(context),
    )..layout();
    return tp.width;
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.maxWidth;
    final textWidth = _measure(widget.text, widget.style);
    final needScroll = textWidth > w;
    final gap = 32.0;
    final loopWidth = textWidth + gap;
    return SizedBox(
      width: w,
      height: (widget.style.fontSize ?? 13) * 1.35,
      child: ClipRect(
        child: needScroll
            ? AnimatedBuilder(
                animation: _c,
                builder: (context, _) {
                  final t = Curves.linear.transform(_c.value);
                  final dx = -loopWidth * t;
                  return ShaderMask(
                    shaderCallback: (rect) {
                      return const LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          Color(0x00FFFFFF),
                          Color(0xFFFFFFFF),
                          Color(0xFFFFFFFF),
                          Color(0x00FFFFFF),
                        ],
                        stops: [0.0, 0.07, 0.93, 1.0],
                      ).createShader(rect);
                    },
                    blendMode: BlendMode.dstIn,
                    child: Transform.translate(
                      offset: Offset(dx, 0),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.text,
                            style: widget.style,
                            maxLines: 1,
                            softWrap: false,
                          ),
                          SizedBox(width: gap),
                          Text(
                            widget.text,
                            style: widget.style,
                            maxLines: 1,
                            softWrap: false,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              )
            : Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  widget.text,
                  style: widget.style,
                  maxLines: 1,
                  softWrap: false,
                ),
              ),
      ),
    );
  }
}

/// Paths of completed `generate_image` results in this assistant turn, in
/// call order and deduplicated. The assistant bubble renders them as inline
/// images instead of a tool-card thumbnail; the tool result keeps the path so
/// the model can reference or edit the image on later turns.
List<String> _generatedImagePaths(Iterable<ToolUIPart>? parts) {
  if (parts == null) return const <String>[];
  final seen = <String>{};
  final paths = <String>[];
  for (final part in parts) {
    if (part.toolName != 'generate_image' || part.loading) continue;
    final path = _imagePathOf(part);
    if (path == null || !seen.add(path)) continue;
    paths.add(path);
  }
  return paths;
}

/// The UI-only `imagePath` extra wins; the tool result's `[image:<path>]`
/// marker is the fallback for rows whose extras never persisted (for example
/// a call without a message id, or a lazily restored tool event).
String? _imagePathOf(ToolUIPart part) {
  final extra = (part.imagePath ?? '').trim();
  if (extra.isNotEmpty) return extra;
  final raw = (part.content ?? '').trim();
  if (raw.isEmpty) return null;
  final match = RegExp(r'\[image:([^\]]+)\]').firstMatch(raw);
  final path = match?.group(1)?.trim();
  return path == null || path.isEmpty ? null : path;
}

@visibleForTesting
List<String> generatedImagePathsForTest(Iterable<ToolUIPart>? parts) =>
    _generatedImagePaths(parts);

/// Source images used by a `generate_image` call: prefers `source_paths` from
/// the success JSON (content is JSON plus an optional `[image:…]` marker),
/// and falls back to the `images` argument so an in-flight or failed edit
/// call still explains what it was based on.
int _imageSourceCountOf(ToolUIPart part) {
  final raw = (part.content ?? '').trim();
  if (raw.isNotEmpty) {
    try {
      final decoded = jsonDecode(raw.split('\n').first);
      if (decoded is Map) {
        final sources = decoded['source_paths'];
        if (sources is List) return sources.length;
      }
    } catch (_) {}
  }
  final images = part.arguments['images'];
  return images is List ? images.length : 0;
}

/// Capability filter for a `generate_image` actionable setup error, or null
/// when the call failed for a non-actionable reason (bad prompt, provider 5xx,
/// budget reached, …). The wire value `image_edit` selects models that accept
/// source images; anything else falls back to text-to-image.
ModelSelectFilter? _imageModelActionFilter(ToolUIPart part) {
  if (part.toolName != 'generate_image') return null;
  final raw = (part.content ?? '').trim();
  if (raw.isEmpty) return null;
  Map<String, dynamic> json;
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return null;
    json = decoded.cast<String, dynamic>();
  } catch (_) {
    return null;
  }
  if ((json['type'] ?? '').toString() != 'tool_error') return null;
  final error = (json['error'] ?? '').toString();
  final actionable =
      (json['requires_user_action'] ?? '').toString() == 'select_image_model' ||
      error == 'image_model_not_configured' ||
      error == 'image_model_unavailable' ||
      error == 'image_model_not_image_output' ||
      error == 'image_api_disabled' ||
      error == 'image_to_image_not_supported';
  if (!actionable) return null;
  final wire = ((json['action'] as Map?)?['filter'] ?? '').toString();
  return wire == 'image_edit'
      ? ModelSelectFilter.imageEdit
      : ModelSelectFilter.imageGeneration;
}

/// The "Choose an image model" card. Shown only for actionable setup errors:
/// the tool stays advertised without a model, and the user fixes the
/// configuration without leaving the chat.
class _ImageModelActionCard extends StatefulWidget {
  const _ImageModelActionCard({
    required this.part,
    required this.filter,
    this.onRetry,
  });

  final ToolUIPart part;
  final ModelSelectFilter filter;
  final VoidCallback? onRetry;

  @override
  State<_ImageModelActionCard> createState() => _ImageModelActionCardState();
}

class _ImageModelActionCardState extends State<_ImageModelActionCard> {
  bool _picking = false;

  Future<void> _pickModel() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final sel = await showModelSelector(context, filter: widget.filter);
      if (sel == null || !mounted) return;
      await context.read<SettingsProvider>().setImageModel(
        sel.providerKey,
        sel.modelId,
      );
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsProvider>();
    final selectedKey = settings.imageModelKey;
    final noCompatibleModels = allowedModelKeysForFilter(
      settings,
      widget.filter,
    ).isEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withOpacity(0.04) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: cs.outlineVariant.withOpacity(0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Lucide.Image, size: 16, color: cs.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.toolNameGenerateImage,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (selectedKey == null) ...[
              Text(
                l10n.imageToolSelectModelTitle,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.imageToolSelectModelBody,
                style: TextStyle(
                  fontSize: 12,
                  color: cs.onSurface.withOpacity(0.65),
                ),
              ),
              const SizedBox(height: 10),
              if (noCompatibleModels) ...[
                Text(
                  l10n.imageToolNoCompatibleModels,
                  style: TextStyle(fontSize: 12, color: cs.error),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ProvidersPage(),
                    ),
                  ),
                  child: Text(l10n.imageToolOpenProviderSettings),
                ),
              ] else
                OutlinedButton(
                  onPressed: _picking ? null : _pickModel,
                  child: Text(l10n.imageToolSelectModelButton),
                ),
            ] else ...[
              Text(
                l10n.imageToolSelectedModel(selectedKey.split('::').last),
                style: TextStyle(
                  fontSize: 12.5,
                  color: cs.onSurface.withOpacity(0.75),
                ),
              ),
              const SizedBox(height: 8),
              if (widget.onRetry != null)
                OutlinedButton(
                  onPressed: widget.onRetry,
                  child: Text(l10n.imageToolRetryButton),
                )
              else
                Text(
                  l10n.imageToolResendHint,
                  style: TextStyle(
                    fontSize: 12,
                    color: cs.onSurface.withOpacity(0.65),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
