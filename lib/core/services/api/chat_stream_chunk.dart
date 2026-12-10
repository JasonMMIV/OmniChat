import '../../models/answer_review.dart';
import '../../models/token_usage.dart';
import 'tool_image_send_status.dart';

/// Tool execution handler contract.
///
/// [toolCallId] carries the provider tool-call id when it is known at
/// execution time (the agent-loop kernel path always provides it; the
/// legacy transport loop provides it at every internal call site too).
/// Handlers key per-call side effects on that real provider id — most
/// importantly the approval Pending event id (P1-1), so a resumed
/// approve/deny decision matches exactly the event the synthetic
/// toolResults upsert wrote.
///
/// Closures with fewer parameters (`(name, args) async => ...`) remain
/// assignable — the named parameter is optional.
typedef ToolCallHandler = Future<String> Function(
  String name,
  Map<String, dynamic> args, {
  String? toolCallId,
});

/// A single unit of streamed output emitted by [ChatApiService.sendMessageStream].
///
/// Kept in its own pure-Dart file (no Flutter imports) so the agent-loop
/// kernel (`lib/core/services/agent/agent_loop.dart`) can consume the
/// transport's chunks without dragging in the Flutter dependency of
/// `chat_api_service.dart`.
class ChatStreamChunk {
  final String content;
  // Optional reasoning delta (when model supports reasoning)
  final String? reasoning;
  final bool isDone;
  final int totalTokens;
  final TokenUsage? usage;
  final List<ToolCallInfo>? toolCalls;
  final List<ToolResultInfo>? toolResults;

  /// Send-time outcome for tool results that carried `[image:...]` markers.
  /// UI-only; the status is persisted onto the matching tool event's extras
  /// so a restored card can still explain why an image was not sent.
  final List<ToolImageSendStatus>? toolImageStatuses;

  // --- L1 retry / silent-interrupt recovery metadata ---
  // These three fields are populated by [ChatApiService.sendMessageStream]
  // when it is about to reissue the same request after a transient or silent
  // failure. Downstream consumers ([chat_actions] and [chat_turn_service])
  // route them to a UI hook so the user sees "正在重試 1/3…" snackbars.
  final String?
  errorKind; // null | 'transient_retry' | 'silent_interrupt_retry'
  final int? attempt; // 1-based upcoming attempt number
  final int? maxAttempts; // total attempts allowed (1 + retries)
  final int? nextRetryInMs; // ms to sleep before the next attempt

  // --- Provider finish metadata ---
  // Captured at the parser level so the L1 retry loop can detect silent
  // interruptions (SSE body that closes without [DONE] / `message_stop` /
  // explicit Gemini `finishReason`). See `stream_interruption.dart`.
  final String? finishReason;
  final bool hasUsage;

  // --- Agent-loop kernel contract ---
  // Populated by the (single-round) transport on its `toolCalls` chunk. The
  // transport owns the provider-specific reasoning-echo policy (e.g.
  // DeepSeek-family `reasoning_content`, OpenRouter `reasoning_details`,
  // Claude thinking blocks, Gemini thought signatures). The kernel forwards
  // these verbatim onto the follow-up assistant `tool_calls` message so
  // multi-round tool calling is provider-valid. UI consumers ignore this
  // field.
  final Map<String, dynamic>? assistantExtras;

  // --- P0-5 soft-stop reason ---
  // Set ONLY on the synthesized terminal chunk the agent-loop driver emits
  // when the kernel stops early at a soft gate (`max_steps` = maxSteps
  // reached, `token_budget` = tokenBudget reached). The UI appends a
  // localized footnote so the user understands the run stopped by policy
  // and can continue with another message (ADR-A4 soft-gate semantics).
  // Hook-veto stops (approval pause) intentionally carry NO reason — the
  // approval card is the user-facing surface for those.
  final String? softStopReason;

  // --- Answer Review v1 (docs/answer_review_plan.md §8) ---
  // Status chunk marker: 'reviewing' / 'reviewed' / 'revising' /
  // 'revision_failed'. Only ever set on a non-done chunk with empty content;
  // the UI routes it to the review card instead of the content accumulator.
  final String? reviewPhase;

  // The current review report. Carried by the `reviewing` / `reviewed` /
  // `revising` / `revision_failed` status chunks and by the single terminal,
  // so the UI can render verdict/issues/timings and persist one final report.
  final AnswerReviewReport? reviewReport;

  // When true, [content] REPLACES the accumulated streaming text instead of
  // being appended (used by the fail-open path to restore the original draft
  // after a failed revision). Defensive whole-text replacement only.
  final bool replaceContent;

  // Terminal-only flag: true when the review phase ran to completion and the
  // final answer was applied (PASS or a successful revision). Never
  // persisted; v1 shows no persistent "reviewed" badge.
  final bool reviewed;

  // Terminal-only: the review + revision token usage. Already included in
  // [usage] (it is the additive subset); surfaced for display / logging so
  // the UI must not add it a second time.
  final TokenUsage? reviewUsage;

  ChatStreamChunk({
    required this.content,
    this.reasoning,
    required this.isDone,
    required this.totalTokens,
    this.usage,
    this.toolCalls,
    this.toolResults,
    this.toolImageStatuses,
    this.errorKind,
    this.attempt,
    this.maxAttempts,
    this.nextRetryInMs,
    this.finishReason,
    this.hasUsage = false,
    this.assistantExtras,
    this.softStopReason,
    this.reviewPhase,
    this.reviewReport,
    this.replaceContent = false,
    this.reviewed = false,
    this.reviewUsage,
  });

  /// Copy with the answer-review / terminal composition fields the driver
  /// needs. Nullable fields cannot be reset to null (the review flow never
  /// needs that); `content`, `usage`, `totalTokens` and the retry metadata
  /// keep their original semantics.
  ChatStreamChunk copyWith({
    String? content,
    String? reasoning,
    bool? isDone,
    int? totalTokens,
    TokenUsage? usage,
    List<ToolCallInfo>? toolCalls,
    List<ToolResultInfo>? toolResults,
    List<ToolImageSendStatus>? toolImageStatuses,
    String? errorKind,
    int? attempt,
    int? maxAttempts,
    int? nextRetryInMs,
    String? finishReason,
    bool? hasUsage,
    Map<String, dynamic>? assistantExtras,
    String? softStopReason,
    String? reviewPhase,
    AnswerReviewReport? reviewReport,
    bool? replaceContent,
    bool? reviewed,
    TokenUsage? reviewUsage,
  }) {
    return ChatStreamChunk(
      content: content ?? this.content,
      reasoning: reasoning ?? this.reasoning,
      isDone: isDone ?? this.isDone,
      totalTokens: totalTokens ?? this.totalTokens,
      usage: usage ?? this.usage,
      toolCalls: toolCalls ?? this.toolCalls,
      toolResults: toolResults ?? this.toolResults,
      toolImageStatuses: toolImageStatuses ?? this.toolImageStatuses,
      errorKind: errorKind ?? this.errorKind,
      attempt: attempt ?? this.attempt,
      maxAttempts: maxAttempts ?? this.maxAttempts,
      nextRetryInMs: nextRetryInMs ?? this.nextRetryInMs,
      finishReason: finishReason ?? this.finishReason,
      hasUsage: hasUsage ?? this.hasUsage,
      assistantExtras: assistantExtras ?? this.assistantExtras,
      softStopReason: softStopReason ?? this.softStopReason,
      reviewPhase: reviewPhase ?? this.reviewPhase,
      reviewReport: reviewReport ?? this.reviewReport,
      replaceContent: replaceContent ?? this.replaceContent,
      reviewed: reviewed ?? this.reviewed,
      reviewUsage: reviewUsage ?? this.reviewUsage,
    );
  }
}

/// A tool call the model asked to run, surfaced in [ChatStreamChunk.toolCalls].
class ToolCallInfo {
  final String id;
  final String name;
  final Map<String, dynamic> arguments;

  /// Whether the agent-loop kernel should execute this call.
  ///
  /// Defaults to `true` (client tool). The transport sets it to `false` for
  /// **provider-native server tools** that it already executed inside the
  /// same turn (Claude `web_search` / `web_fetch`): the chunk still drives
  /// the UI tool card, but the kernel must not run it again or append a
  /// client tool_result for a server-generated id (the transport's own
  /// `toolResults` chunk carries the server result).
  final bool execute;

  /// Non-null when the transport could not decode the model's raw
  /// `arguments` JSON even after the control-character repair.
  ///
  /// The call is still surfaced (UI card + replay keep the provider's id),
  /// but the driver must NOT execute it: `AgentOrchestrator` and
  /// `SubagentRunner` return a `invalid_tool_arguments` tool_error instead,
  /// so a malformed payload fails loud and self-corrects rather than running
  /// with `{}` and producing a misleading MCP schema error.
  final String? argumentsError;

  ToolCallInfo({
    required this.id,
    required this.name,
    required this.arguments,
    this.execute = true,
    this.argumentsError,
  });
}

/// The completed result of a tool call, surfaced in
/// [ChatStreamChunk.toolResults] so UI / persistence layers can update the
/// tool card for that call.
class ToolResultInfo {
  final String id;
  final String name;
  final Map<String, dynamic> arguments;
  final String content;
  ToolResultInfo({
    required this.id,
    required this.name,
    required this.arguments,
    required this.content,
  });
}
