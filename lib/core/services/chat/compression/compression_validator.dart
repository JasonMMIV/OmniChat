import '../../api/chat_stream_chunk.dart' show ToolCallInfo;
import 'compression_prompts.dart';

/// Result of validating one compression model response.
class CompressionValidationResult {
  const CompressionValidationResult({
    required this.ok,
    this.content,
    this.failureKey,
    this.failureDetail,
    this.warningKey,
  });

  final bool ok;

  /// Cleaned summary (outer `<summary>` wrapper removed).
  final String? content;

  /// Stable failure key: `truncated`, `content_filter`, `tool_call`,
  /// `refusal`, `pause_turn`, `silent_interrupt`, `empty`, `wrong_shape`,
  /// `template_leak`, `section_missing`.
  final String? failureKey;

  final String? failureDetail;

  /// `summary_too_large` — apply is allowed, the card shows a badge.
  final String? warningKey;

  bool get hasWarning => warningKey != null;
}

class CompressionValidator {
  const CompressionValidator._();

  static CompressionValidationResult validate({
    required String content,
    required List<ToolCallInfo>? toolCalls,
    required String? finishReason,
    required bool hasUsage,
    required String templateId,
    required int sourceTokens,
    int? summaryTokens,
  }) {
    final reason = (finishReason ?? '').trim();
    final lowerReason = reason.toLowerCase();
    if (lowerReason == 'length' || lowerReason == 'max_tokens') {
      return const CompressionValidationResult(
        ok: false,
        failureKey: 'truncated',
        failureDetail: 'The model hit its output token limit.',
      );
    }
    if (lowerReason == 'content_filter' || lowerReason == 'safety') {
      return const CompressionValidationResult(
        ok: false,
        failureKey: 'content_filter',
        failureDetail: 'The provider blocked the summary.',
      );
    }
    if (lowerReason == 'tool_use' ||
        lowerReason == 'tool_calls' ||
        lowerReason == 'function_call') {
      return const CompressionValidationResult(
        ok: false,
        failureKey: 'tool_call',
        failureDetail: 'The model tried to call a tool.',
      );
    }
    if (lowerReason == 'refusal') {
      return const CompressionValidationResult(
        ok: false,
        failureKey: 'refusal',
        failureDetail: 'The model refused to summarize.',
      );
    }
    if (lowerReason == 'pause_turn') {
      return const CompressionValidationResult(
        ok: false,
        failureKey: 'pause_turn',
        failureDetail: 'The provider paused the turn.',
      );
    }
    if (reason.isEmpty && !hasUsage) {
      return const CompressionValidationResult(
        ok: false,
        failureKey: 'silent_interrupt',
        failureDetail: 'The stream ended without a finish marker or usage.',
      );
    }
    if (toolCalls != null && toolCalls.isNotEmpty) {
      return const CompressionValidationResult(
        ok: false,
        failureKey: 'tool_call',
        failureDetail: 'The model returned tool calls.',
      );
    }

    var cleaned = content.trim();
    if (cleaned.isEmpty) {
      return const CompressionValidationResult(
        ok: false,
        failureKey: 'empty',
        failureDetail: 'The summary is empty.',
      );
    }

    // Models sometimes echo the envelope they are asked to omit. Strip a
    // single outer <summary> wrapper; any checkpoint wrapper is a failure.
    if (cleaned.startsWith('<summary>') && cleaned.endsWith('</summary>')) {
      cleaned = cleaned
          .substring('<summary>'.length, cleaned.length - '</summary>'.length)
          .trim();
    }
    if (cleaned.isEmpty) {
      return const CompressionValidationResult(
        ok: false,
        failureKey: 'empty',
        failureDetail: 'The summary is empty after unwrapping.',
      );
    }
    if (cleaned.contains('<conversation_checkpoint>') ||
        cleaned.contains('</conversation_checkpoint>') ||
        cleaned.contains('<source_material>') ||
        cleaned.contains('</source_material>') ||
        cleaned.contains('<compression_contract>') ||
        RegExp(r'\{(?:locale|focus|target_tokens|source_material|content)\}')
            .hasMatch(cleaned)) {
      return const CompressionValidationResult(
        ok: false,
        failureKey: 'template_leak',
        failureDetail: 'The output contains protocol wrappers or placeholders.',
      );
    }

    if (templateId != kCompressionTemplateCustom) {
      final lower = cleaned.toLowerCase();
      final objective = _hasAny(lower, <String>['objective', '目標', '目标']);
      final currentState = _hasAny(lower, <String>[
        'current state',
        '目前狀態',
        '目前状态',
      ]);
      final nextSteps = _hasAny(lower, <String>['next steps', '下一步']);
      final decisions = _hasAny(lower, <String>['decisions', '決策', '决策']);
      final workState = _hasAny(lower, <String>['work state', '工作狀態', '工作状态']);
      final nextMove = _hasAny(lower, <String>['next move', '下一步行動', '下一步行动']);
      final ok = templateId == kCompressionTemplateCodeAgent
          ? objective && (workState || nextMove)
          : objective && (currentState || nextSteps || decisions);
      if (!ok) {
        return const CompressionValidationResult(
          ok: false,
          failureKey: 'section_missing',
          failureDetail: 'The summary is missing required sections.',
        );
      }
    }

    final warning =
        summaryTokens != null &&
            summaryTokens >= (sourceTokens * 0.5).round() &&
            sourceTokens > 0
        ? 'summary_too_large'
        : null;
    return CompressionValidationResult(
      ok: true,
      content: cleaned,
      warningKey: warning,
    );
  }

  static bool _hasAny(String haystack, List<String> needles) {
    for (final needle in needles) {
      if (haystack.contains(needle)) return true;
    }
    return false;
  }
}
