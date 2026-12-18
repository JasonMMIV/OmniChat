import '../../models/message_usage.dart';
import '../../models/token_usage.dart';
import '../../providers/settings_provider.dart';
import 'cost_estimator.dart';
import 'pricing_types.dart';

export 'pricing_types.dart';

enum UsageWire {
  openaiChat,
  openaiResponses,
  anthropicMessages,
  gemini,
  openaiImages,
}

class ProviderUsageParseResult {
  const ProviderUsageParseResult({
    required this.buckets,
    required this.tokenUsage,
    required this.messageUsage,
  });

  final UsageBuckets buckets;
  final TokenUsage tokenUsage;
  final MessageUsage messageUsage;
}

/// Shared, pure-Dart provider usage parser used at every transport parsing
/// point. Pricing lookups are synchronous against in-memory caches; network
/// refresh never happens here.
abstract final class ProviderUsageParser {
  static ProviderUsageParseResult? parse({
    required Map rawUsage,
    required UsageWire wire,
    required ProviderConfig config,
    required String logicalModelId,
    required String upstreamModelId,
    bool allowPricing = true,
  }) {
    if (rawUsage.isEmpty) return null;
    final raw = rawUsage.cast<String, dynamic>();
    final buckets = parseBuckets(raw, wire);
    final hasOpenCodeBlock = raw['opencode'] is Map;

    MessageUsage messageUsage;
    if (hasOpenCodeBlock) {
      // OpenCode legacy path wins; a generic top-level usage.cost is ignored.
      final legacy = MessageUsage.tryParseOpenCode(raw);
      messageUsage =
          legacy ??
          MessageUsage.unknown(
            reason: CostUnavailableReason.missingPrice,
            inputTokens: buckets.uncachedInput,
            outputTokens: buckets.output,
            reasoningTokens: buckets.reasoning,
            cacheReadTokens: buckets.cacheRead,
            cacheWriteTokens: buckets.cacheWrite,
            cacheWrite5mTokens: buckets.cacheWrite5m,
            cacheWrite1hTokens: buckets.cacheWrite1h,
          );
    } else {
      final provisional = MessageUsage(
        costKind: CostKind.unknown,
        costUnavailableReason: CostUnavailableReason.missingPrice,
        inputTokens: buckets.uncachedInput,
        outputTokens: buckets.output,
        reasoningTokens: buckets.reasoning,
        cacheReadTokens: buckets.cacheRead,
        cacheWriteTokens: buckets.cacheWrite,
        cacheWrite5mTokens: buckets.cacheWrite5m,
        cacheWrite1hTokens: buckets.cacheWrite1h,
      );
      messageUsage = CostResolver.resolveMessageUsage(
        usage: provisional,
        buckets: buckets,
        config: config,
        logicalModelId: logicalModelId,
        upstreamModelId: upstreamModelId,
        rawUsage: raw,
        allowTokenPricing: wire == UsageWire.openaiImages
            ? false
            : allowPricing,
      );
    }

    final totalPrompt = buckets.totalInputTokens;
    final totalOutput = buckets.output;
    final wireTotal = wire == UsageWire.gemini
        ? _readInt(raw['totalTokenCount'] ?? raw['total_token_count'])
        : null;
    final totalTokens = wireTotal != null && wireTotal > 0
        ? wireTotal
        : totalPrompt + totalOutput;
    final tokenUsage = TokenUsage(
      promptTokens: totalPrompt,
      completionTokens: totalOutput,
      cachedTokens: buckets.cacheRead,
      totalTokens: totalTokens,
      messageUsage: messageUsage,
    );
    return ProviderUsageParseResult(
      buckets: buckets,
      tokenUsage: tokenUsage,
      messageUsage: messageUsage,
    );
  }

  static TokenUsage? parseTokenUsage({
    required Map rawUsage,
    required UsageWire wire,
    required ProviderConfig config,
    required String logicalModelId,
    required String upstreamModelId,
    bool allowPricing = true,
  }) {
    try {
      return parse(
        rawUsage: rawUsage,
        wire: wire,
        config: config,
        logicalModelId: logicalModelId,
        upstreamModelId: upstreamModelId,
        allowPricing: allowPricing,
      )?.tokenUsage;
    } catch (_) {
      // Fail closed: a malformed usage block still yields a cost-unknown
      // snapshot instead of silently dropping the message's usage telemetry.
      return TokenUsage(
        messageUsage: MessageUsage.unknown(
          reason: CostUnavailableReason.incompleteUsage,
        ),
      );
    }
  }

  static UsageBuckets parseBuckets(Map raw, UsageWire wire) {
    switch (wire) {
      case UsageWire.openaiChat:
      case UsageWire.openaiImages:
        return _parseOpenAIChat(raw);
      case UsageWire.openaiResponses:
        return _parseOpenAIResponses(raw);
      case UsageWire.anthropicMessages:
        return _parseAnthropic(raw);
      case UsageWire.gemini:
        return _parseGemini(raw);
    }
  }

  /// Merge multiple usage snapshots by bucket max (used for Anthropic
  /// `message_start` + `message_delta`). Numeric fields never decrease and
  /// nested maps merge recursively; a later output-only event never erases
  /// input/cache fields from the start event.
  static Map<String, dynamic>? mergeRawUsageSnapshots(
    Map<String, dynamic>? a,
    Map<String, dynamic>? b,
  ) {
    if (a == null) return b == null ? null : Map<String, dynamic>.from(b);
    if (b == null) return Map<String, dynamic>.from(a);
    final out = <String, dynamic>{};
    final keys = <String>{...a.keys, ...b.keys};
    for (final key in keys) {
      final av = a[key];
      final bv = b[key];
      if (av is Map && bv is Map) {
        out[key] = mergeRawUsageSnapshots(
          av.cast<String, dynamic>(),
          bv.cast<String, dynamic>(),
        );
      } else if (av is num && bv is num) {
        out[key] = bv >= av ? bv : av;
      } else {
        out[key] = bv ?? av;
      }
    }
    return out;
  }

  static UsageBuckets _parseOpenAIChat(Map raw) {
    final detailsRaw =
        raw['prompt_tokens_details'] ?? raw['input_tokens_details'];
    final details = detailsRaw is Map
        ? detailsRaw.cast<String, dynamic>()
        : null;
    final prompt = _max0(
      _readInt(raw['prompt_tokens'] ?? raw['input_tokens']) ?? 0,
    );
    final completion = _max0(
      _readInt(raw['completion_tokens'] ?? raw['output_tokens']) ?? 0,
    );
    final cached = _max0(_readInt(details?['cached_tokens']) ?? 0);
    final cacheWritePresent =
        details?.containsKey('cache_write_tokens') == true ||
        raw.containsKey('cache_write_tokens');
    final cacheWrite = _max0(
      _readInt(details?['cache_write_tokens'] ?? raw['cache_write_tokens']) ??
          0,
    );
    final completionDetailsRaw =
        raw['completion_tokens_details'] ?? raw['output_tokens_details'];
    final completionDetails = completionDetailsRaw is Map
        ? completionDetailsRaw.cast<String, dynamic>()
        : null;
    final reasoning = _max0(
      _readInt(completionDetails?['reasoning_tokens']) ?? 0,
    );
    final rawUncached = prompt - cached - cacheWrite;
    final inconsistent = rawUncached < 0;
    return UsageBuckets(
      uncachedInput: inconsistent ? 0 : rawUncached,
      cacheRead: cached,
      cacheWrite: cacheWrite,
      output: completion,
      reasoning: reasoning,
      inconsistent: inconsistent,
      inputReported:
          raw.containsKey('prompt_tokens') || raw.containsKey('input_tokens'),
      outputReported:
          raw.containsKey('completion_tokens') ||
          raw.containsKey('output_tokens'),
      cacheReadReported: details?.containsKey('cached_tokens') == true,
      cacheWriteReported: cacheWritePresent,
      reasoningReported:
          completionDetails?.containsKey('reasoning_tokens') == true,
    );
  }

  static UsageBuckets _parseOpenAIResponses(Map raw) {
    final detailsRaw =
        raw['input_tokens_details'] ?? raw['prompt_tokens_details'];
    final details = detailsRaw is Map
        ? detailsRaw.cast<String, dynamic>()
        : null;
    final prompt = _max0(
      _readInt(raw['input_tokens'] ?? raw['prompt_tokens']) ?? 0,
    );
    final completion = _max0(
      _readInt(raw['output_tokens'] ?? raw['completion_tokens']) ?? 0,
    );
    final cached = _max0(_readInt(details?['cached_tokens']) ?? 0);

    final ttlDetailsRaw =
        raw['cache_write_tokens_details'] ??
        details?['cache_write_tokens_details'];
    final ttlDetails = ttlDetailsRaw is Map
        ? ttlDetailsRaw.cast<String, dynamic>()
        : null;
    final hasExplicitCacheWrite =
        details?.containsKey('cache_write_tokens') == true ||
        raw.containsKey('cache_write_tokens');
    var cacheWrite = _readInt(
      details?['cache_write_tokens'] ?? raw['cache_write_tokens'],
    );
    if (cacheWrite == null && ttlDetails != null && ttlDetails.isNotEmpty) {
      var sum = 0;
      for (final value in ttlDetails.values) {
        final parsed = _readInt(value);
        if (parsed != null && parsed > 0) sum += parsed;
      }
      cacheWrite = sum;
    }
    final cacheWriteTokens = _max0(cacheWrite ?? 0);
    final cacheWriteReported =
        hasExplicitCacheWrite ||
        ttlDetails != null &&
            (raw.containsKey('cache_write_tokens_details') ||
                details?.containsKey('cache_write_tokens_details') == true);

    final reasoningDetailsRaw =
        raw['output_tokens_details'] ?? raw['completion_tokens_details'];
    final reasoningDetails = reasoningDetailsRaw is Map
        ? reasoningDetailsRaw.cast<String, dynamic>()
        : null;
    final reasoning = _max0(
      _readInt(reasoningDetails?['reasoning_tokens']) ?? 0,
    );
    final rawUncached = prompt - cached - cacheWriteTokens;
    final inconsistent = rawUncached < 0;
    return UsageBuckets(
      uncachedInput: inconsistent ? 0 : rawUncached,
      cacheRead: cached,
      cacheWrite: cacheWriteTokens,
      output: completion,
      reasoning: reasoning,
      inconsistent: inconsistent,
      inputReported:
          raw.containsKey('input_tokens') || raw.containsKey('prompt_tokens'),
      outputReported:
          raw.containsKey('output_tokens') ||
          raw.containsKey('completion_tokens'),
      cacheReadReported: details?.containsKey('cached_tokens') == true,
      cacheWriteReported: cacheWriteReported,
      reasoningReported:
          reasoningDetails?.containsKey('reasoning_tokens') == true,
    );
  }

  static UsageBuckets _parseAnthropic(Map raw) {
    final input = _max0(_readInt(raw['input_tokens']) ?? 0);
    final output = _max0(_readInt(raw['output_tokens']) ?? 0);
    final cacheRead = _max0(_readInt(raw['cache_read_input_tokens']) ?? 0);
    final cacheCreationMapRaw = raw['cache_creation'];
    final cacheCreationMap = cacheCreationMapRaw is Map
        ? cacheCreationMapRaw.cast<String, dynamic>()
        : null;
    final c5 = _readInt(cacheCreationMap?['ephemeral_5m_input_tokens']);
    final c1 = _readInt(cacheCreationMap?['ephemeral_1h_input_tokens']);
    var cacheCreation = _max0(
      _readInt(raw['cache_creation_input_tokens']) ?? 0,
    );
    if (cacheCreation <= 0 && (c5 != null || c1 != null)) {
      cacheCreation = _max0((c5 ?? 0) + (c1 ?? 0));
    }
    final cacheWrite5m = _max0(c5 ?? 0);
    final cacheWrite1h = _max0(c1 ?? 0);
    final genericCacheWrite = _max0(
      cacheCreation - cacheWrite5m - cacheWrite1h,
    );
    return UsageBuckets(
      uncachedInput: input,
      cacheRead: cacheRead,
      cacheWrite: genericCacheWrite,
      cacheWrite5m: cacheWrite5m,
      cacheWrite1h: cacheWrite1h,
      output: output,
      inputReported: raw.containsKey('input_tokens'),
      outputReported: raw.containsKey('output_tokens'),
      // Anthropic's schema treats absent cache fields as zero.
      cacheReadReported: true,
      cacheWriteReported: true,
      cacheWrite5mReported: c5 != null,
      cacheWrite1hReported: c1 != null,
    );
  }

  static UsageBuckets _parseGemini(Map raw) {
    final prompt = _max0(
      _readInt(raw['promptTokenCount'] ?? raw['prompt_token_count']) ?? 0,
    );
    final toolPrompt = _max0(
      _readInt(
            raw['toolUsePromptTokenCount'] ??
                raw['tool_use_prompt_token_count'],
          ) ??
          0,
    );
    final candidates = _max0(
      _readInt(raw['candidatesTokenCount'] ?? raw['candidates_token_count']) ??
          0,
    );
    final cached = _max0(
      _readInt(
            raw['cachedContentTokenCount'] ?? raw['cached_content_token_count'],
          ) ??
          0,
    );
    final thoughts = _max0(
      _readInt(raw['thoughtsTokenCount'] ?? raw['thoughts_token_count']) ?? 0,
    );
    final rawUncached = prompt + toolPrompt - cached;
    final inconsistent = rawUncached < 0;
    return UsageBuckets(
      uncachedInput: inconsistent ? 0 : rawUncached,
      cacheRead: cached,
      output: candidates + thoughts,
      reasoning: thoughts,
      inconsistent: inconsistent,
      inputReported:
          raw.containsKey('promptTokenCount') ||
          raw.containsKey('prompt_token_count') ||
          raw.containsKey('toolUsePromptTokenCount') ||
          raw.containsKey('tool_use_prompt_token_count'),
      outputReported:
          raw.containsKey('candidatesTokenCount') ||
          raw.containsKey('candidates_token_count'),
      cacheReadReported: true,
      cacheWriteReported: false,
      reasoningReported:
          raw.containsKey('thoughtsTokenCount') ||
          raw.containsKey('thoughts_token_count'),
    );
  }
}

int? _readInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim());
  return null;
}

int _max0(int value) => value < 0 ? 0 : value;
