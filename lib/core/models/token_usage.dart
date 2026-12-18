import 'message_usage.dart';

class TokenUsage {
  final int promptTokens;
  final int completionTokens;
  final int cachedTokens;
  final int totalTokens;

  /// Helper (subagent/AI Team) tokens spent on behalf of this message. Counted
  /// in [totalTokens] (cost) but NEVER in promptTokens — the context-usage ring
  /// measures the parent prompt only (plan A3 / §P1-4).
  final int subagentTokens;

  /// Cost/billing telemetry for this message. Null only when the provider
  /// response carried no usage block at all (or on legacy tests).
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

  bool get hasTokenUsage =>
      promptTokens > 0 ||
      completionTokens > 0 ||
      cachedTokens > 0 ||
      totalTokens > 0 ||
      subagentTokens > 0;

  /// Effective usage snapshot for aggregate operations: a side with tokens
  /// but no parsed MessageUsage must degrade the aggregate to unknown rather
  /// than silently disappearing from the total.
  MessageUsage? get effectiveMessageUsage {
    final existing = messageUsage;
    if (existing != null) return existing;
    if (!hasTokenUsage) return null;
    final uncached = promptTokens > cachedTokens
        ? promptTokens - cachedTokens
        : 0;
    return MessageUsage.unknown(
      inputTokens: uncached,
      outputTokens: completionTokens,
      cacheReadTokens: cachedTokens,
    );
  }

  TokenUsage merge(TokenUsage other) {
    // For streaming responses:
    // - prompt tokens: take max (usually stays constant after initial value)
    // - completion tokens: take max (grows as response streams)
    // - cached tokens: take max (usually set once)
    // Cost/provenance uses snapshot merge (max buckets, keep more complete
    // amount, never sum chunks).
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
      messageUsage: MessageUsage.mergeSnapshot(
        messageUsage,
        other.messageUsage,
      ),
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
      messageUsage: MessageUsage.accumulate(
        effectiveMessageUsage,
        other.effectiveMessageUsage,
      ),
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
    final reviewHasUsage = review.messageUsage != null || review.hasTokenUsage;
    return TokenUsage(
      promptTokens: promptTokens,
      completionTokens: completionTokens + review.completionTokens,
      cachedTokens: cachedTokens,
      totalTokens: baseTotal + revTotal,
      subagentTokens: subagentTokens,
      messageUsage: reviewHasUsage
          ? MessageUsage.accumulate(
              effectiveMessageUsage,
              review.effectiveMessageUsage,
            )
          : messageUsage,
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
      messageUsage: MessageUsage.accumulate(
        effectiveMessageUsage,
        other.effectiveMessageUsage,
      ),
    );
  }

  MessageUsage? toMessageUsage() => messageUsage;

  /// Attach a provider-agnostic parsed usage snapshot. Null preserves the
  /// existing snapshot (a token-only chunk must never erase costs).
  TokenUsage withMessageUsage(MessageUsage? parsed) {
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
