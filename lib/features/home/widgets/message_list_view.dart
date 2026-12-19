import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/answer_review.dart';
import '../../../core/models/chat_message.dart';
import '../../../core/models/context_checkpoint.dart';
import '../../../core/models/conversation.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/providers/assistant_provider.dart';
import '../../../core/services/chat/compression/context_projection.dart';
import '../../../core/services/video/video_model_capabilities.dart';
import '../../../core/services/skills/skill_invocations.dart';
import '../../../l10n/app_localizations.dart';
import '../../../utils/platform_utils.dart';
import '../../../shared/widgets/ios_checkbox.dart';
import '../../chat/widgets/answer_review_card.dart';
import '../../chat/widgets/chat_message_widget.dart';
import '../../chat/widgets/context_checkpoint_card.dart';
import '../../chat/widgets/message_more_sheet.dart';
import '../../chat/widgets/message_usage_resolver.dart';
import '../../chat/widgets/message_usage_sheet.dart';
import '../controllers/stream_controller.dart' as stream_ctrl;
import '../controllers/streaming_content_notifier.dart';
import '../utils/chat_layout_constants.dart';
import 'model_icon.dart';
import 'new_chat_empty_state.dart';

/// Callback types for message list view actions
typedef OnVersionChange = Future<void> Function(String groupId, int version);
typedef OnRegenerateMessage = void Function(ChatMessage message);
typedef OnResendMessage = void Function(ChatMessage message);
typedef OnTranslateMessage = void Function(ChatMessage message);
typedef OnEditMessage = void Function(ChatMessage message);
typedef OnDeleteMessage = Future<void> Function(
  ChatMessage message,
  Map<String, List<ChatMessage>> byGroup,
);
typedef OnForkConversation = Future<void> Function(ChatMessage message);
typedef OnShareMessage = void Function(
  int messageIndex,
  List<ChatMessage> messages,
);
typedef OnSpeakMessage = Future<void> Function(ChatMessage message);

/// Data class for reasoning UI state
class ReasoningUiState {
  final String? text;
  final bool expanded;
  final bool loading;
  final DateTime? startAt;
  final DateTime? finishedAt;
  final VoidCallback? onToggle;

  const ReasoningUiState({
    this.text,
    this.expanded = false,
    this.loading = false,
    this.startAt,
    this.finishedAt,
    this.onToggle,
  });
}

/// Data class for translation UI state
class TranslationUiState {
  final bool expanded;
  final VoidCallback? onToggle;

  const TranslationUiState({this.expanded = true, this.onToggle});
}

/// Widget that displays the chat message list.
///
/// This widget extracts the ListView.builder logic from HomePageState
/// to reduce coupling and improve maintainability.
class MessageListView extends StatelessWidget {
  const MessageListView({
    super.key,
    required this.scrollController,
    required this.messages,
    required this.versionSelections,
    required this.currentConversation,
    required this.messageKeys,
    required this.reasoning,
    required this.reasoningSegments,
    required this.toolParts,
    this.videoParts = const <String, VideoGenerationUIPart>{},
    this.onVideoCancel,
    this.onVideoRetryDownload,
    this.onVideoRegenerate,
    this.onVideoDelete,
    this.onVideoLoadPrompt,
    this.answerReviews = const <String, AnswerReviewRecord>{},
    this.contextCheckpoints = const <ContextCheckpoint>[],
    this.onEditCheckpoint,
    this.onRestoreOriginalCheckpoint,
    this.onRecompressCheckpoint,
    this.onRevokeCheckpoint,
    this.onRestoreCheckpoint,
    this.onDeleteCheckpoint,
    required this.processGroupExplicitOpen,
    required this.translations,
    required this.selecting,
    required this.selectedItems,
    required this.dividerPadding,
    this.pinnedStreamingMessageId,
    this.isPinnedIndicatorActive = false,
    this.streamingContentNotifier,
    this.onVersionChange,
    this.onRegenerateMessage,
    this.onResendMessage,
    this.onTranslateMessage,
    this.onEditMessage,
    this.onDeleteMessage,
    this.onForkConversation,
    this.onShareMessage,
    this.onSpeakMessage,
    this.onToggleSelection,
    this.onToggleReasoning,
    this.onToggleTranslation,
    this.onToggleReasoningSegment,
    this.onToggleProcessGroup,
    this.buildPinnedStreamingIndicator,
    this.onSubmitAskUserAnswer,
    this.onResolveApproval,
    this.onToolDetailLoaded,
    this.onContinueSubagent,
  });

  final ScrollController scrollController;
  final List<ChatMessage> messages;
  final Map<String, int> versionSelections;
  final Conversation? currentConversation;
  final Map<String, GlobalKey> messageKeys;
  final Map<String, stream_ctrl.ReasoningData> reasoning;
  final Map<String, List<stream_ctrl.ReasoningSegmentData>> reasoningSegments;
  final Map<String, List<ToolUIPart>> toolParts;

  /// Persisted video-generation parts by assistant message id.
  final Map<String, VideoGenerationUIPart> videoParts;
  final void Function(VideoGenerationUIPart part)? onVideoCancel;
  final void Function(String assistantMessageId)? onVideoRetryDownload;
  final void Function(VideoGenerationUIPart part)? onVideoRegenerate;
  final void Function(VideoGenerationUIPart part)? onVideoDelete;
  final void Function(VideoGenerationUIPart part)? onVideoLoadPrompt;

  /// Persisted answer-review cards by assistant message id.
  final Map<String, AnswerReviewRecord> answerReviews;

  /// Manual compression checkpoints for this conversation. Active/revoked
  /// rows are placed on the timeline (three-level fallback anchor).
  final List<ContextCheckpoint> contextCheckpoints;
  final void Function(ContextCheckpoint checkpoint)? onEditCheckpoint;
  final void Function(ContextCheckpoint checkpoint)?
  onRestoreOriginalCheckpoint;
  final void Function(ContextCheckpoint checkpoint)? onRecompressCheckpoint;
  final void Function(ContextCheckpoint checkpoint)? onRevokeCheckpoint;
  final void Function(ContextCheckpoint checkpoint)? onRestoreCheckpoint;
  final void Function(ContextCheckpoint checkpoint)? onDeleteCheckpoint;

  /// 過程收褶 (process folding): explicit fold pins per assistant message.
  /// null = follow the live verdict (B2); true/false = user-pinned and it
  /// wins over the run state (B1 forced-open still bypasses it).
  final Map<String, bool> processGroupExplicitOpen;
  final Map<String, TranslationUiState> translations;
  final bool selecting;
  final Set<String> selectedItems;
  final EdgeInsetsGeometry dividerPadding;
  final String? pinnedStreamingMessageId;
  final bool isPinnedIndicatorActive;

  /// Lightweight notifier for streaming content updates.
  /// When provided, streaming messages will use ValueListenableBuilder
  /// to avoid full page rebuilds.
  final StreamingContentNotifier? streamingContentNotifier;

  // Callbacks
  final OnVersionChange? onVersionChange;
  final OnRegenerateMessage? onRegenerateMessage;
  final OnResendMessage? onResendMessage;
  final OnTranslateMessage? onTranslateMessage;
  final OnEditMessage? onEditMessage;
  final OnDeleteMessage? onDeleteMessage;
  final OnForkConversation? onForkConversation;
  final OnShareMessage? onShareMessage;
  final OnSpeakMessage? onSpeakMessage;
  final void Function(String messageId, bool selected)? onToggleSelection;
  final void Function(String messageId)? onToggleReasoning;
  final void Function(String messageId)? onToggleTranslation;
  final void Function(String messageId, int segmentIndex)?
  onToggleReasoningSegment;

  /// 過程收褶: the process-group header was tapped on [messageId]'s group.
  /// The wrapping receives the open state the widget is currently rendering
  /// plus the B1 forced-open verdict; the call site pins the flipped state
  /// and ignores taps while a user-action card holds the group open.
  final void Function(String messageId, bool open, bool forcedOpen)?
  onToggleProcessGroup;
  final Widget Function()? buildPinnedStreamingIndicator;

  /// P1-3: submit an ask_user answer (resumes generation).
  final void Function(
    String assistantMessageId,
    String toolCallId,
    Map<String, dynamic> answerPayload,
  )?
  onSubmitAskUserAnswer;

  /// P1-1: resolve an approval-pending tool call (approve/deny, resumes).
  final Future<void> Function(
    String assistantMessageId,
    String toolCallId, {
    required bool approve,
  })?
  onResolveApproval;

  /// Writes a lazily loaded tool detail back into the timeline part so the
  /// next expand can reuse the in-memory arguments/body/diff.
  final void Function(
    String assistantMessageId,
    String toolCallId,
    Map<String, dynamic> detail,
  )?
  onToolDetailLoaded;

  /// Direct `@profile` result card: Continue pre-fills the composer and keeps
  /// the helper session id for the next send.
  final void Function(String profileId, String sessionId)? onContinueSubagent;

  /// Collapse message versions to show only selected version per group.
  List<ChatMessage> _collapseVersions(List<ChatMessage> items) =>
      collapseMessageVersions(items, versionSelections);

  /// Group messages by their group ID for version navigation.
  Map<String, List<ChatMessage>> _groupMessages(List<ChatMessage> items) {
    final Map<String, List<ChatMessage>> byGroup =
        <String, List<ChatMessage>>{};
    for (final m in items) {
      final gid = (m.groupId ?? m.id);
      byGroup.putIfAbsent(gid, () => <ChatMessage>[]).add(m);
    }
    return byGroup;
  }

  /// Build the context divider widget shown at truncate position.
  Widget _buildContextDivider(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final label = l10n.homePageIsolateContext;
    return Row(
      children: [
        Expanded(
          child: Divider(
            color: cs.outlineVariant.withOpacity(0.6),
            height: 1,
            thickness: 1,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: cs.onSurface.withOpacity(0.6),
            ),
          ),
        ),
        Expanded(
          child: Divider(
            color: cs.outlineVariant.withOpacity(0.6),
            height: 1,
            thickness: 1,
          ),
        ),
      ],
    );
  }

  GlobalKey _keyForMessage(String id) =>
      messageKeys.putIfAbsent(id, () => GlobalKey(debugLabel: 'msg:$id'));

  /// Newest collapsed message that carries a successful `write_todos` part.
  /// Failed/interrupted plans are skipped so an older valid plan keeps the
  /// one expanded card (Phase 3-3).
  String? _latestTodoMessageIdFor(List<ChatMessage> collapsed) {
    for (var i = collapsed.length - 1; i >= 0; i--) {
      final parts = toolParts[collapsed[i].id];
      if (parts == null || parts.isEmpty) continue;
      if (parts.any(isSuccessfulTodoToolPart)) return collapsed[i].id;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    // Stable snapshot for this build (collapse versions)
    final collapsedMessages = _collapseVersions(messages);
    final byGroup = _groupMessages(messages);

    // Plan M4: only the newest assistant turn can carry the OAuth recovery
    // card; older failures would otherwise accumulate cards for one account.
    String? lastAssistantMessageId;
    for (final m in collapsedMessages.reversed) {
      if (m.role == 'assistant') {
        lastAssistantMessageId = m.id;
        break;
      }
    }

    // Phase 3-3: only the newest successful plan card starts expanded.
    final latestTodoMessageId = _latestTodoMessageIdFor(collapsedMessages);

    // Map persisted truncateIndex (raw message count) to collapsed index
    final int truncRaw = currentConversation?.truncateIndex ?? -1;
    int truncCollapsed = -1;
    if (truncRaw > 0) {
      final seen = <String>{};
      final int limit = truncRaw < messages.length ? truncRaw : messages.length;
      int count = 0;
      for (int i = 0; i < limit; i++) {
        final gid0 = (messages[i].groupId ?? messages[i].id);
        if (seen.add(gid0)) count++;
      }
      truncCollapsed = count - 1;
    }

    // Manual checkpoints: three-level fallback placement (after source end →
    // before keep anchor → list top). Cards never disappear silently.
    // `placeContextCheckpoints` indexes the post-truncate collapsed list while
    // this ListView renders the full collapsed list, so shift every anchored
    // placement past the isolation divider. `listTop` intentionally stays at
    // the very top of the conversation.
    final placements = placeContextCheckpoints(
      messages: messages,
      versionSelections: versionSelections,
      conversation: currentConversation,
      checkpoints: contextCheckpoints,
    );
    final placementOffset = truncCollapsed >= 0 ? truncCollapsed + 1 : 0;
    final placementsByIndex = <int, List<ContextCheckpointPlacement>>{};
    for (final placement in placements) {
      final index = placement.anchorKind == ContextCheckpointAnchorKind.listTop
          ? 0
          : placement.messageIndex + placementOffset;
      (placementsByIndex[index] ??= <ContextCheckpointPlacement>[]).add(
        placement,
      );
    }
    final hasTrailingPlacements = placementsByIndex.containsKey(
      collapsedMessages.length,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final horizontalPad =
            ((constraints.maxWidth - ChatLayoutConstants.maxContentWidth) / 2)
                .clamp(0.0, double.infinity);

        if (collapsedMessages.isEmpty) {
          final topPlacements =
              placementsByIndex[0] ?? const <ContextCheckpointPlacement>[];
          final topCards = _buildCheckpointCards(
            context,
            topPlacements,
            collapsedOverride: collapsedMessages,
          );
          return Stack(
            children: [
              Positioned.fill(
                child: NewChatEmptyState(
                  currentConversation: currentConversation,
                ),
              ),
              if (topPlacements.isNotEmpty)
                Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPad + 12,
                      10,
                      horizontalPad + 12,
                      0,
                    ),
                    child: topCards,
                  ),
                ),
              if (isPinnedIndicatorActive &&
                  buildPinnedStreamingIndicator != null)
                buildPinnedStreamingIndicator!(),
            ],
          );
        }

        final list = ListView.builder(
          controller: scrollController,
          padding: EdgeInsets.fromLTRB(
            horizontalPad,
            8,
            horizontalPad,
            isPinnedIndicatorActive ? 28 : 16,
          ),
          itemCount: collapsedMessages.length + (hasTrailingPlacements ? 1 : 0),
          // 桌面版以 manual 避免捲動時觸發 keyboard-dismiss（unfocus）
          // 導致文字選取消失；行動版維持 onDrag 捲動收起鍵盤。
          keyboardDismissBehavior: PlatformUtils.isDesktopTarget
              ? ScrollViewKeyboardDismissBehavior.manual
              : ScrollViewKeyboardDismissBehavior.onDrag,
          itemBuilder: (context, index) {
            if (index == collapsedMessages.length) {
              return _buildCheckpointCards(
                context,
                placementsByIndex[index] ??
                    const <ContextCheckpointPlacement>[],
                collapsedOverride: collapsedMessages,
              );
            }
            if (index < 0 || index >= collapsedMessages.length) {
              return const SizedBox.shrink();
            }
            return _buildMessageItem(
              context,
              index: index,
              messages: collapsedMessages,
              byGroup: byGroup,
              truncCollapsed: truncCollapsed,
              lastAssistantMessageId: lastAssistantMessageId,
              latestTodoMessageId: latestTodoMessageId,
              leadingPlacements:
                  placementsByIndex[index] ??
                  const <ContextCheckpointPlacement>[],
            );
          },
        );

        return Stack(
          children: [
            list,
            if (isPinnedIndicatorActive &&
                buildPinnedStreamingIndicator != null)
              buildPinnedStreamingIndicator!(),
          ],
        );
      },
    );
  }

  Widget _buildMessageItem(
    BuildContext context, {
    required int index,
    required List<ChatMessage> messages,
    required Map<String, List<ChatMessage>> byGroup,
    required int truncCollapsed,
    required String? lastAssistantMessageId,
    required String? latestTodoMessageId,
    List<ContextCheckpointPlacement> leadingPlacements =
        const <ContextCheckpointPlacement>[],
  }) {
    final message = messages[index];
    final r = reasoning[message.id];
    final t = translations[message.id];
    final chatScale = context.watch<SettingsProvider>().chatFontScale;
    final assistant = context.watch<AssistantProvider>().currentAssistant;
    final useAssist = assistant?.useAssistantAvatar == true;
    final showDivider = truncCollapsed >= 0 && index == truncCollapsed;
    final gid = (message.groupId ?? message.id);
    final vers = (byGroup[gid] ?? const <ChatMessage>[]).toList()
      ..sort((a, b) => a.version.compareTo(b.version));
    int selectedIdx =
        versionSelections[gid] ?? (vers.isNotEmpty ? vers.length - 1 : 0);
    final total = vers.length;
    if (selectedIdx < 0) selectedIdx = 0;
    if (total > 0 && selectedIdx > total - 1) selectedIdx = total - 1;
    final showMsgNav = context.watch<SettingsProvider>().showMessageNavButtons;
    final effectiveTotal = showMsgNav ? total : 1;
    final effectiveIndex = showMsgNav ? selectedIdx : 0;

    // Check if this is a streaming message that should use ValueListenableBuilder
    final isStreaming =
        message.isStreaming &&
        message.role == 'assistant' &&
        streamingContentNotifier != null &&
        streamingContentNotifier!.hasNotifier(message.id);

    return Column(
      key: _keyForMessage(message.id),
      mainAxisSize: MainAxisSize.min,
      children: [
        if (leadingPlacements.isNotEmpty)
          _buildCheckpointCards(
            context,
            leadingPlacements,
            collapsedOverride: messages,
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (selecting &&
                (message.role == 'user' || message.role == 'assistant'))
              Padding(
                padding: const EdgeInsets.only(left: 10, right: 6),
                child: IosCheckbox(
                  value: selectedItems.contains(message.id),
                  onChanged: (v) {
                    onToggleSelection?.call(message.id, v);
                  },
                ),
              ),
            Expanded(
              child: Builder(
                builder: (context) {
                  final textScale = MediaQuery.textScaleFactorOf(context);
                  final baseMediaQuery = context
                      .getInheritedWidgetOfExactType<MediaQuery>();
                  final baseData = baseMediaQuery?.data;
                  return MediaQuery(
                    // Keep chat font scaling without rebuilding on keyboard insets.
                    data: (baseData ?? MediaQuery.of(context)).copyWith(
                      textScaleFactor: textScale * chatScale,
                    ),
                    child: isStreaming
                        ? _buildStreamingMessageWidget(
                            context,
                            message: message,
                            index: index,
                            messages: messages,
                            byGroup: byGroup,
                            r: r,
                            t: t,
                            useAssist: useAssist,
                            assistant: assistant,
                            showMsgNav: showMsgNav,
                            gid: gid,
                            selectedIdx: selectedIdx,
                            total: total,
                            effectiveIndex: effectiveIndex,
                            effectiveTotal: effectiveTotal,
                            lastAssistantMessageId: lastAssistantMessageId,
                            latestTodoMessageId: latestTodoMessageId,
                          )
                        : _buildChatMessageWidget(
                            context,
                            message: message,
                            index: index,
                            messages: messages,
                            byGroup: byGroup,
                            r: r,
                            t: t,
                            useAssist: useAssist,
                            assistant: assistant,
                            showMsgNav: showMsgNav,
                            gid: gid,
                            selectedIdx: selectedIdx,
                            total: total,
                            effectiveIndex: effectiveIndex,
                            effectiveTotal: effectiveTotal,
                            lastAssistantMessageId: lastAssistantMessageId,
                            latestTodoMessageId: latestTodoMessageId,
                            answerReview: _persistedAnswerReview(message),
                          ),
                  );
                },
              ),
            ),
          ],
        ),
        if (showDivider)
          Padding(
            padding: dividerPadding,
            child: _buildContextDivider(context),
          ),
      ],
    );
  }

  Widget _buildCheckpointCards(
    BuildContext context,
    List<ContextCheckpointPlacement> placements, {
    List<ChatMessage>? collapsedOverride,
  }) {
    if (placements.isEmpty) return const SizedBox.shrink();
    final collapsed = collapsedOverride ?? _collapseVersions(messages);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final placement in placements)
          Builder(
            builder: (context) {
              final checkpoint = placement.checkpoint;
              var sourceChanged = false;
              if (checkpoint.isActive && !placement.sourceDeleted) {
                final fingerprint = buildContextFingerprint(
                  collapsed,
                  startGroupId: checkpoint.sourceStartGroupId,
                  endGroupId: checkpoint.sourceEndGroupId,
                );
                sourceChanged =
                    fingerprint.isNotEmpty &&
                    fingerprint != checkpoint.sourceFingerprint;
              }
              final summaryTooLarge =
                  checkpoint.sourceTokens > 0 &&
                  checkpoint.summaryTokens >=
                      (checkpoint.sourceTokens * 0.5).round();
              return ContextCheckpointCard(
                checkpoint: checkpoint,
                active: checkpoint.isActive,
                sourceDeleted: placement.sourceDeleted,
                coveredByIsolation: placement.coveredByIsolation,
                sourceChanged: sourceChanged,
                summaryTooLarge: summaryTooLarge,
                onEdit: onEditCheckpoint == null
                    ? null
                    : () => onEditCheckpoint!(checkpoint),
                onRestoreOriginal: onRestoreOriginalCheckpoint == null
                    ? null
                    : () => onRestoreOriginalCheckpoint!(checkpoint),
                onRecompress: onRecompressCheckpoint == null
                    ? null
                    : () => onRecompressCheckpoint!(checkpoint),
                onRevoke: onRevokeCheckpoint == null
                    ? null
                    : () => onRevokeCheckpoint!(checkpoint),
                onRestore: onRestoreCheckpoint == null
                    ? null
                    : () => onRestoreCheckpoint!(checkpoint),
                onDelete: onDeleteCheckpoint == null
                    ? null
                    : () => onDeleteCheckpoint!(checkpoint),
              );
            },
          ),
      ],
    );
  }

  AnswerReviewViewData? _persistedAnswerReview(ChatMessage message) {
    if (message.role != 'assistant') return null;
    final record = answerReviews[message.id];
    if (record == null) return null;
    return AnswerReviewViewData(
      report: record.report,
      draft: record.draft,
      finalText: message.content,
      live: false,
      draftTruncated: record.report.draftTruncated,
    );
  }

  AnswerReviewViewData? _liveAnswerReview(
    StreamingContentData data,
    String finalText,
  ) {
    final report = data.reviewReport;
    if (report == null && data.reviewPhase == null) return null;
    return AnswerReviewViewData(
      report: report ?? AnswerReviewReport(phase: data.reviewPhase!),
      draft: data.reviewDraft,
      finalText: finalText,
      live: true,
      draftTruncated: report?.draftTruncated ?? false,
    );
  }

  /// Build a streaming message widget that uses ValueListenableBuilder
  /// to avoid full page rebuilds during streaming.
  Widget _buildStreamingMessageWidget(
    BuildContext context, {
    required ChatMessage message,
    required int index,
    required List<ChatMessage> messages,
    required Map<String, List<ChatMessage>> byGroup,
    required stream_ctrl.ReasoningData? r,
    required TranslationUiState? t,
    required bool useAssist,
    required dynamic assistant,
    required bool showMsgNav,
    required String gid,
    required int selectedIdx,
    required int total,
    required int effectiveIndex,
    required int effectiveTotal,
    required String? lastAssistantMessageId,
    required String? latestTodoMessageId,
  }) {
    return ValueListenableBuilder<StreamingContentData>(
      valueListenable: streamingContentNotifier!.getNotifier(message.id),
      builder: (context, data, child) {
        // Use streaming content if available, otherwise fall back to message content
        final displayContent = data.content.isNotEmpty
            ? data.content
            : message.content;
        final displayTokens = data.totalTokens > 0
            ? data.totalTokens
            : message.totalTokens;
        final retry = data.retryStatus;

        // Create a modified message with streaming content
        final streamingMessage = message.copyWith(
          content: displayContent,
          totalTokens: displayTokens,
          aiTeamProposalsJson:
              data.aiTeamProposalsJson ?? message.aiTeamProposalsJson,
        );

        // Update reasoning text from streaming data while preserving expanded state from r
        // This allows user to toggle expanded state during streaming without it being reset
        stream_ctrl.ReasoningData? streamingReasoning = r;
        if (data.reasoningText != null && data.reasoningText!.isNotEmpty) {
          if (r != null) {
            // Update the existing ReasoningData object's text fields
            // but preserve the expanded state that user may have toggled
            r.text = data.reasoningText!;
            r.startAt = data.reasoningStartAt;
            if (data.reasoningFinishedAt != null) {
              r.finishedAt = data.reasoningFinishedAt;
            }
            streamingReasoning = r;
          } else {
            // No existing reasoning data, create new one
            streamingReasoning = stream_ctrl.ReasoningData()
              ..text = data.reasoningText!
              ..startAt = data.reasoningStartAt
              ..finishedAt = data.reasoningFinishedAt
              ..expanded = false;
          }
        }

        // Wrap in RepaintBoundary to isolate repaints from affecting other widgets
        return RepaintBoundary(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (retry != null)
                _RetryIndicator(
                  attempt: retry.attempt,
                  maxAttempts: retry.maxAttempts,
                  isSilentInterrupt: retry.isSilentInterrupt,
                ),
              _buildChatMessageWidget(
                context,
                message: streamingMessage,
                index: index,
                messages: messages,
                byGroup: byGroup,
                r: streamingReasoning,
                t: t,
                useAssist: useAssist,
                assistant: assistant,
                showMsgNav: showMsgNav,
                gid: gid,
                selectedIdx: selectedIdx,
                total: total,
                effectiveIndex: effectiveIndex,
                effectiveTotal: effectiveTotal,
                lastAssistantMessageId: lastAssistantMessageId,
                latestTodoMessageId: latestTodoMessageId,
                answerReview: _liveAnswerReview(data, displayContent),
                answerReviewLive: true,
              ),
            ],
          ),
        );
      },
    );
  }

  /// Names of skills invoked via valid `/skill <name>` tokens in the nearest
  /// preceding user message — the prompt of [index]'s assistant reply — in
  /// token order, deduped. Empty when there is no such message or no tokens.
  static List<String> _skillNamesFromPrecedingUserMessage(
    List<ChatMessage> messages,
    int index,
  ) {
    for (var i = index - 1; i >= 0; i--) {
      final m = messages[i];
      if (m.role != 'user') continue;
      return SkillInvocations.extractSkillNames(m.content);
    }
    return const <String>[];
  }

  /// Build the actual ChatMessageWidget with all its properties.
  Widget _buildChatMessageWidget(
    BuildContext context, {
    required ChatMessage message,
    required int index,
    required List<ChatMessage> messages,
    required Map<String, List<ChatMessage>> byGroup,
    required stream_ctrl.ReasoningData? r,
    required TranslationUiState? t,
    required bool useAssist,
    required dynamic assistant,
    required bool showMsgNav,
    required String gid,
    required int selectedIdx,
    required int total,
    required int effectiveIndex,
    required int effectiveTotal,
    required String? lastAssistantMessageId,
    required String? latestTodoMessageId,
    AnswerReviewViewData? answerReview,
    bool answerReviewLive = false,
  }) {
    final videoPart = message.role == 'assistant'
        ? videoParts[message.id]
        : null;
    final isVideoUserMessage =
        message.role == 'user' &&
        videoParts.values.any((p) => p.userMessageId == message.id);
    return ChatMessageWidget(
      message: message,
      videoPart: videoPart,
      isVideoUserMessage: isVideoUserMessage,
      onVideoCancel: videoPart != null && onVideoCancel != null
          ? () => onVideoCancel!(videoPart)
          : null,
      onVideoRetryDownload: videoPart != null && onVideoRetryDownload != null
          ? () => onVideoRetryDownload!(videoPart.messageId)
          : null,
      onVideoRegenerate: videoPart != null && onVideoRegenerate != null
          ? () => onVideoRegenerate!(videoPart)
          : null,
      onVideoDelete: videoPart != null && onVideoDelete != null
          ? () => onVideoDelete!(videoPart)
          : null,
      onVideoLoadPrompt: videoPart != null && onVideoLoadPrompt != null
          ? () => onVideoLoadPrompt!(videoPart)
          : null,
      versionIndex: effectiveIndex,
      versionCount: effectiveTotal,
      onPrevVersion: (showMsgNav && selectedIdx > 0 && !isVideoUserMessage)
          ? () => onVersionChange?.call(gid, selectedIdx - 1)
          : null,
      onNextVersion:
          (showMsgNav && selectedIdx < total - 1 && !isVideoUserMessage)
          ? () => onVersionChange?.call(gid, selectedIdx + 1)
          : null,
      modelIcon:
          (!useAssist &&
              message.role == 'assistant' &&
              message.providerId != null &&
              message.modelId != null)
          ? CurrentModelIcon(
              providerKey: message.providerId,
              modelId: message.modelId,
              size: 30,
            )
          : null,
      showModelIcon: useAssist
          ? false
          : context.watch<SettingsProvider>().showModelIcon,
      useAssistantAvatar: useAssist && message.role == 'assistant',
      assistantName: useAssist ? (assistant?.name ?? 'Assistant') : null,
      assistantAvatar: useAssist ? (assistant?.avatar ?? '') : null,
      showUserAvatar: context.watch<SettingsProvider>().showUserAvatar,
      showTokenStats: context.watch<SettingsProvider>().showTokenStats,
      hideStreamingIndicator:
          isPinnedIndicatorActive && (message.id == pinnedStreamingMessageId),
      reasoningText: (message.role == 'assistant') ? (r?.text ?? '') : null,
      reasoningExpanded: (message.role == 'assistant')
          ? (r?.expanded ?? false)
          : false,
      reasoningLoading: (message.role == 'assistant')
          ? (r?.finishedAt == null && (r?.text.isNotEmpty == true))
          : false,
      reasoningStartAt: (message.role == 'assistant') ? r?.startAt : null,
      reasoningFinishedAt: (message.role == 'assistant') ? r?.finishedAt : null,
      // 過程收褶: the process group's end (last segment / tool call finished) —
      // the header timer's freeze anchor, distinct from the thinking end.
      reasoningProcessFinishedAt: (message.role == 'assistant')
          ? r?.processFinishedAt
          : null,
      // …and its start: the first process event (first tool call OR first
      // thinking token), which a tool-only turn has no reasoning for.
      reasoningProcessStartedAt: (message.role == 'assistant')
          ? r?.processStartedAt
          : null,
      onToggleReasoning: (message.role == 'assistant' && r != null)
          ? () => onToggleReasoning?.call(message.id)
          : null,
      translationExpanded: t?.expanded ?? true,
      onToggleTranslation:
          (message.translation != null &&
              message.translation!.isNotEmpty &&
              t != null)
          ? () => onToggleTranslation?.call(message.id)
          : null,
      // `/skill` load rows (2026-10-06): the assembly-time /skill injection
      // creates no tool event, so the assistant side derives the invoked
      // skill names from the turn's user message and renders static 載入技能
      // rows (the `/skill` counterpart of the autonomous `skill` tool card).
      userInvokedSkillNames: message.role == 'assistant'
          ? _skillNamesFromPrecedingUserMessage(messages, index)
          : const <String>[],
      onRegenerate: message.role == 'assistant'
          ? () => onRegenerateMessage?.call(message)
          : null,
      onResend: message.role == 'user' && !isVideoUserMessage
          ? () => onResendMessage?.call(message)
          : null,
      onTranslate: message.role == 'assistant'
          ? () => onTranslateMessage?.call(message)
          : null,
      onSpeak: message.role == 'assistant'
          ? () => onSpeakMessage?.call(message)
          : null,
      onEdit:
          ((message.role == 'user' && !isVideoUserMessage) ||
              (message.role == 'assistant' && videoPart == null))
          ? () => onEditMessage?.call(message)
          : null,
      onDelete: message.role == 'user'
          ? () => onDeleteMessage?.call(message, byGroup)
          : null,
      onMore: isVideoUserMessage || videoPart != null
          ? null
          : () async {
              final action = await showMessageMoreSheet(context, message);
              if (action == MessageMoreAction.delete) {
                await onDeleteMessage?.call(message, byGroup);
              } else if (action == MessageMoreAction.edit) {
                onEditMessage?.call(message);
              } else if (action == MessageMoreAction.fork) {
                await onForkConversation?.call(message);
              } else if (action == MessageMoreAction.share) {
                onShareMessage?.call(index, messages);
              } else if (action == MessageMoreAction.usage) {
                final usage = resolveMessageUsage(message);
                if (usage != null) {
                  await showMessageUsageSheet(context, usage);
                }
              }
            },
      toolParts: message.role == 'assistant' ? toolParts[message.id] : null,
      latestTodoMessageId: message.role == 'assistant'
          ? latestTodoMessageId
          : null,
      answerReview: answerReview,
      answerReviewLive: answerReviewLive,
      showOAuthRecovery:
          message.role == 'assistant' &&
          !message.isStreaming &&
          message.id == lastAssistantMessageId,
      processGroupExplicitOpen: message.role == 'assistant'
          ? processGroupExplicitOpen[message.id]
          : null,
      onSubmitAskUserAnswer: onSubmitAskUserAnswer,
      onResolveApproval: onResolveApproval,
      onToolDetailLoaded: onToolDetailLoaded,
      onContinueSubagent: onContinueSubagent,
      onToggleProcessGroup: message.role == 'assistant'
          ? (open, forcedOpen) =>
                onToggleProcessGroup?.call(message.id, open, forcedOpen)
          : null,
      reasoningSegments: message.role == 'assistant'
          ? (() {
              final segments = reasoningSegments[message.id];
              if (segments == null || segments.isEmpty) return null;
              return segments
                  .asMap()
                  .entries
                  .map(
                    (entry) => ReasoningSegment(
                      text: entry.value.text,
                      expanded: entry.value.expanded,
                      loading:
                          entry.value.finishedAt == null &&
                          entry.value.text.isNotEmpty,
                      onToggle: () =>
                          onToggleReasoningSegment?.call(message.id, entry.key),
                      toolStartIndex: entry.value.toolStartIndex,
                    ),
                  )
                  .toList();
            })()
          : null,
    );
  }
}

/// Inline Answer Review v1 indicator rendered above the streaming message
/// bubble (docs/answer_review_plan.md §9.7). Shows the review phase while it
/// is in flight; `reviewed=true` renders no persistent badge (v1).
/// Inline retry indicator rendered above the streaming message bubble
/// while the L1 retry loop is in flight. Designed to survive snackbar
/// queue churn (terminal error snackbars fire ~7 s after retries
/// begin, visually replacing the retry toast) so the user can always
/// see that the system is working on a fix.
class _RetryIndicator extends StatelessWidget {
  const _RetryIndicator({
    required this.attempt,
    required this.maxAttempts,
    required this.isSilentInterrupt,
  });

  final int attempt;
  final int maxAttempts;
  final bool isSilentInterrupt;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    // A muted info-color pill — sits above the bubble but doesn't
    // dominate the visual hierarchy.
    final color = theme.colorScheme.primary;
    return Container(
      margin: const EdgeInsets.only(left: 12, bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 12,
            height: 12,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            isSilentInterrupt
                ? l10n.streamRetrySilentInProgress(attempt, maxAttempts)
                : l10n.streamRetryInProgress(attempt, maxAttempts),
            style: theme.textTheme.bodySmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
