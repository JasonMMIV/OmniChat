import 'message_usage.dart';

class TokenUsage {
  final int promptTokens;
  final int completionTokens;
  final int cachedTokens;
  final int totalTokens;

  /// Helper (subagent) tokens spent on behalf of this message. Counted in
  /// [totalTokens] (cost) but NEVER in promptTokens — the context-usage ring
  /// measures the parent prompt only (plan A3 / §P1-4).
  final int subagentTokens;

  /// OpenCode-only cost/billing telemetry. Null for every other provider.
  final MessageUsage? messageUsage;

  const TokenUsage({
    this.promptTokens = 0,
    this.completionTokens = 0,
    this.cachedTokens = 0,
    this.totalTokens = 0,
    this.subagentTokens = 0,
    this.messageUsage,
  });

  double? get costUsd => messageUsage?.costUsd;
  double? get listCostUsd => messageUsage?.listCostUsd;
  double? get allowanceUsd => messageUsage?.allowanceUsd;
  String? get billingSource => messageUsage?.billingSource;
  bool get estimated => messageUsage?.estimated ?? false;

  TokenUsage merge(TokenUsage other) {
    // For streaming responses:
    // - prompt tokens: take max (usually stays constant after initial value)
    // - completion tokens: take max (grows as response streams)
    // - cached tokens: take max (usually set once)
    // A later non-null cost snapshot replaces the earlier one; an unrelated
    // token-only update never erases it.
    final prompt = other.promptTokens > 0 ? other.promptTokens : promptTokens;
    final completion = other.completionTokens > 0
        ? other.completionTokens
        : completionTokens;
    final cached = other.cachedTokens > 0 ? other.cachedTokens : cachedTokens;
    final subagent = other.subagentTokens > subagentTokens
        ? other.subagentTokens
        : subagentTokens;
    // Helper tokens belong to the total; dropping them here would erase usage
    // reported by a previous spawn (plan P1-4 review fix).
    final total = prompt + completion + subagent;
    return TokenUsage(
      promptTokens: prompt,
      completionTokens: completion,
      cachedTokens: cached,
      totalTokens: total,
      subagentTokens: subagent,
      messageUsage: other.messageUsage ?? messageUsage,
    );
  }

  /// Additive union used by the answer-review phase (§8.4 of
  /// docs/answer_review_plan.md): every column is summed, an all-zero total
  /// falls back to prompt + completion, and cost snapshots accumulate via
  /// [MessageUsage.accumulate].
  ///
  /// Do NOT use [merge] here — merge is the streaming max semantics and
  /// recomputes `totalTokens` as prompt + completion, which would erase the
  /// kernel's multi-round cumulative total.
  TokenUsage sum(TokenUsage other) {
    final p = promptTokens + other.promptTokens;
    final c = completionTokens + other.completionTokens;
    final s = subagentTokens + other.subagentTokens;
    // Helper tokens are already included in each side's `totalTokens`, so the
    // totals are added as-is (adding `s` again would double-count).
    final t = totalTokens + other.totalTokens;
    return TokenUsage(
      promptTokens: p,
      completionTokens: c,
      cachedTokens: cachedTokens + other.cachedTokens,
      totalTokens: t > 0 ? t : p + c + s,
      subagentTokens: s,
      messageUsage: MessageUsage.accumulate(messageUsage, other.messageUsage),
    );
  }

  /// Fold internal answer-review / revision usage onto the main run's usage
  /// without inflating the context-window watermark (`promptTokens` /
  /// `cachedTokens`). Only `completionTokens`, `totalTokens`, and cost
  /// snapshots (`messageUsage`) are accumulated (Answer Review v2).
  TokenUsage withReviewUsage(TokenUsage review) {
    final baseTotal = totalTokens > 0
        ? totalTokens
        : promptTokens + completionTokens + subagentTokens;
    final revTotal = review.totalTokens > 0
        ? review.totalTokens
        : review.promptTokens + review.completionTokens;
    return TokenUsage(
      promptTokens: promptTokens,
      completionTokens: completionTokens + review.completionTokens,
      cachedTokens: cachedTokens,
      totalTokens: baseTotal + revTotal,
      subagentTokens: subagentTokens,
      messageUsage: MessageUsage.accumulate(messageUsage, review.messageUsage),
    );
  }

  /// Token counts still follow the streaming max semantics; costs are summed.
  /// Use this only at multi-round tool aggregation points.
  TokenUsage accumulate(TokenUsage other) {
    final merged = merge(other);
    return TokenUsage(
      promptTokens: merged.promptTokens,
      completionTokens: merged.completionTokens,
      cachedTokens: merged.cachedTokens,
      totalTokens: merged.totalTokens,
      subagentTokens: merged.subagentTokens,
      messageUsage: MessageUsage.accumulate(messageUsage, other.messageUsage),
    );
  }

  MessageUsage? toMessageUsage() => messageUsage;

  /// Applies `usage.opencode` without touching any generic cost field.
  TokenUsage withOpenCodeUsage(Map? rawUsage) {
    final parsed = MessageUsage.tryParseOpenCode(rawUsage);
    if (parsed == null) return this;
    return TokenUsage(
      promptTokens: promptTokens,
      completionTokens: completionTokens,
      cachedTokens: cachedTokens,
      totalTokens: totalTokens,
      subagentTokens: subagentTokens,
      messageUsage: parsed,
    );
  }
}
