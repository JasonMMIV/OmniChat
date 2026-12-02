import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../../../providers/settings_provider.dart' show ProviderConfig;
import '../../api/chat_api_service.dart';
import '../../api/chat_stream_chunk.dart' show ToolCallInfo;
import '../../api/context_overflow.dart' show isContextOverflowError;
import '../../api/stream_retry_policy.dart';
import '../../agent/compaction/context_trim.dart'
    show estimateApiMessagesTokens;
import 'compression_prompts.dart';
import 'compression_validator.dart';
import 'turn_range_planner.dart';

class CompressionRunRequest {
  const CompressionRunRequest({
    required this.config,
    required this.modelId,
    required this.conversationId,
    required this.requestId,
    required this.prefixMessages,
    required this.toolDefs,
    required this.plan,
    required this.locale,
    required this.templateId,
    required this.renderSource,
    this.focus,
    this.customTemplate,
    this.thinkingBudget = 0,
    this.windowTokens = 200000,
    this.desiredMaxTokens = 8192,
    this.preferTextSource = false,
  });

  final ProviderConfig config;
  final String modelId;
  final String conversationId;

  /// Unique per compression run; a late cancel must never kill a newer run.
  final String requestId;

  /// Full system + tools + history prefix assembled without side effects.
  final List<Map<String, dynamic>> prefixMessages;
  final List<Map<String, dynamic>> toolDefs;
  final CompressionPlan plan;
  final String locale;
  final String templateId;
  final String? focus;
  final String? customTemplate;

  /// 0 = thinking disabled (default); null = provider auto.
  final int? thinkingBudget;

  final int windowTokens;
  final int desiredMaxTokens;

  /// When the compression model does not support tools, skip the structured
  /// full-prefix layer and use the textual tool-record fallback instead.
  final bool preferTextSource;

  /// Renders the compressed range at an OpenCode degradation level.
  final String Function(int level, int maxChars) renderSource;
}

class CompressionRunResult {
  const CompressionRunResult({
    this.summary,
    this.errorKey,
    this.errorDetail,
    this.warningKey,
    this.modelProvider,
    this.modelId,
    this.summaryTokens,
    this.usedLayer = 1,
    this.overflowRetries = 0,
  });

  final String? summary;
  final String? errorKey;
  final String? errorDetail;
  final String? warningKey;
  final String? modelProvider;
  final String? modelId;
  final int? summaryTokens;
  final int usedLayer;
  final int overflowRetries;

  bool get ok => summary != null && summary!.trim().isNotEmpty;
}

class CompressionRunner {
  const CompressionRunner._();

  /// Per-model memory of providers that reject a thinking budget with a 400.
  /// Keeping this process-local avoids paying the failed request twice.
  static final Set<String> _thinkingUnsupportedModels = <String>{};

  @visibleForTesting
  static void debugResetThinkingFallback() =>
      _thinkingUnsupportedModels.clear();

  static Future<CompressionRunResult> run(
    CompressionRunRequest request, {
    void Function(String stage)? onStage,
  }) async {
    onStage?.call('preparing');
    final prefix = request.prefixMessages;
    final system = prefix
        .where((m) => m['role'] == 'system')
        .take(1)
        .toList(growable: false);
    final inputCeiling = _inputCeiling(request);
    var candidates = _buildInitialCandidates(request, system);
    var candidate = _pickCandidate(candidates, inputCeiling);

    var overflowRetries = 0;
    var payloadRetried = false;
    var lengthRetried = false;
    var nudgeRetried = false;
    var thinkingFallbackRetried = false;
    var targetOverride = _clampTarget(
      request,
      request.plan.summaryTargetTokens,
    );

    while (true) {
      onStage?.call(overflowRetries > 0 ? 'retrying' : 'requesting');
      final estimatedInput = estimateApiMessagesTokens(candidate.messages);
      final effectiveMaxTokens = _effectiveMaxTokens(
        request,
        estimatedInput: estimatedInput,
      );
      _AttemptResult attempt;
      try {
        attempt = await _sendOnce(
          request,
          messages: candidate.messages,
          maxTokens: effectiveMaxTokens,
          thinkingBudget: _thinkingBudgetFor(request),
          includeTools: candidate.includeTools,
          onStage: onStage,
        );
      } on StreamCancelledException {
        return const CompressionRunResult(errorKey: 'cancelled');
      } on ApiHttpException catch (error) {
        if (error.statusCode == 400 && isContextOverflowError(error)) {
          if (overflowRetries >= 4) {
            return CompressionRunResult(
              errorKey: 'context_overflow',
              errorDetail: error.body,
              overflowRetries: overflowRetries,
            );
          }
          final scale = const <double>[0.85, 0.70, 0.50, 0.35][overflowRetries];
          overflowRetries++;
          final rebuilt = _buildOverflowCandidate(request, system, scale);
          if (rebuilt == null) {
            return CompressionRunResult(
              errorKey: 'context_overflow',
              errorDetail: error.body,
              overflowRetries: overflowRetries,
            );
          }
          candidate = rebuilt;
          continue;
        }
        if (error.statusCode == 413 && !payloadRetried) {
          payloadRetried = true;
          final rebuilt = _buildOverflowCandidate(request, system, 0.70);
          if (rebuilt != null) {
            candidate = rebuilt;
            continue;
          }
        }
        if (_isThinking400(error) && !thinkingFallbackRetried) {
          thinkingFallbackRetried = true;
          _thinkingUnsupportedModels.add(
            '${request.config.id}::${request.modelId}',
          );
          continue;
        }
        return CompressionRunResult(
          errorKey: 'http_${error.statusCode}',
          errorDetail: error.body,
          overflowRetries: overflowRetries,
        );
      } catch (error) {
        return CompressionRunResult(
          errorKey: 'transport',
          errorDetail: error.toString(),
          overflowRetries: overflowRetries,
        );
      }

      if (attempt.errorKind != null) {
        return CompressionRunResult(
          errorKey: 'transport',
          errorDetail: attempt.errorKind,
          overflowRetries: overflowRetries,
        );
      }

      onStage?.call('validating');
      final content = attempt.content.trim();
      final summaryTokens = (content.length / 3).ceil();
      final validation = CompressionValidator.validate(
        content: content,
        toolCalls: attempt.toolCalls,
        finishReason: attempt.finishReason,
        hasUsage: attempt.hasUsage,
        templateId: (request.customTemplate ?? '').trim().isNotEmpty
            ? kCompressionTemplateCustom
            : request.templateId,
        sourceTokens: request.plan.sourceTokens,
        summaryTokens: summaryTokens,
      );

      if (validation.ok) {
        return CompressionRunResult(
          summary: validation.content,
          warningKey: validation.warningKey,
          modelProvider: request.config.id,
          modelId: request.modelId,
          summaryTokens: summaryTokens,
          usedLayer: candidate.layer,
          overflowRetries: overflowRetries,
        );
      }

      final failure = validation.failureKey ?? 'wrong_shape';
      if (failure == 'truncated' && !lengthRetried) {
        lengthRetried = true;
        // Never re-send an identical request: when the output cap is already
        // limited by the window, the only useful retry is a smaller target.
        targetOverride = _clampTarget(request, (targetOverride * 0.8).round());
        candidate = _buildFallbackCandidate(
          request,
          system,
          level: 1,
          layer: 3,
          targetOverride: targetOverride,
        );
        continue;
      }
      if ((failure == 'section_missing' || failure == 'wrong_shape') &&
          !nudgeRetried) {
        nudgeRetried = true;
        candidate = _Candidate(
          messages: <Map<String, dynamic>>[
            ...candidate.messages,
            <String, dynamic>{
              'role': 'user',
              'content':
                  'The previous attempt was rejected: $failure. Produce the '
                  'complete required Markdown sections now, with no wrapper '
                  'tags and no tool calls.',
            },
          ],
          layer: candidate.layer,
          targetOverride: targetOverride,
          includeTools: candidate.includeTools,
        );
        continue;
      }
      return CompressionRunResult(
        errorKey: failure,
        errorDetail: validation.failureDetail,
        overflowRetries: overflowRetries,
      );
    }
  }

  static int _clampTarget(CompressionRunRequest request, int target) {
    final cap = request.desiredMaxTokens > 0 ? request.desiredMaxTokens : 8192;
    final floor = cap < 512 ? cap : 512;
    return target.clamp(floor, cap).toInt();
  }

  static int _reserveFor(int window) =>
      (window * 0.15).round().clamp(16000, 1000000).toInt();

  static int _inputCeiling(CompressionRunRequest request) {
    final window = request.windowTokens <= 0 ? 200000 : request.windowTokens;
    final reserve = _reserveFor(window);
    return window -
        reserve -
        request.desiredMaxTokens.clamp(1024, 16384).toInt();
  }

  static int _effectiveMaxTokens(
    CompressionRunRequest request, {
    required int estimatedInput,
  }) {
    final window = request.windowTokens <= 0 ? 200000 : request.windowTokens;
    final allowed = window - estimatedInput - _reserveFor(window);
    final capped = allowed.clamp(1024, 1 << 30).toInt();
    return request.desiredMaxTokens < capped
        ? request.desiredMaxTokens
        : capped;
  }

  static List<_Candidate> _buildInitialCandidates(
    CompressionRunRequest request,
    List<Map<String, dynamic>> system,
  ) {
    final note = _sourceNote(request);
    final layer1Instruction = buildCompressionPrompt(
      CompressionPromptInput(
        templateId: request.templateId,
        sourceMaterial: note,
        locale: request.locale,
        targetTokens: _clampTarget(request, request.plan.summaryTargetTokens),
        rangeHasToolEvents: request.plan.rangeHasToolEvents,
        previousSummary: request.plan.previousCheckpointSummary,
        focus: request.focus,
        customTemplate: request.customTemplate,
      ),
    );
    final layer1 = _Candidate(
      messages: <Map<String, dynamic>>[
        ...request.prefixMessages,
        <String, dynamic>{
          'role': 'user',
          'content': layer1Instruction.instruction,
        },
      ],
      layer: 1,
    );
    return <_Candidate>[
      if (!request.preferTextSource) layer1,
      _buildFallbackCandidate(request, system, level: 1, layer: 2),
      _buildFallbackCandidate(request, system, level: 2, layer: 3),
      _buildFallbackCandidate(request, system, level: 3, layer: 4),
      _buildFallbackCandidate(
        request,
        system,
        level: 4,
        layer: 4,
        maxChars: (_inputCeiling(request) * 3 * 0.8).round(),
      ),
    ];
  }

  static _Candidate? _buildOverflowCandidate(
    CompressionRunRequest request,
    List<Map<String, dynamic>> system,
    double fraction,
  ) {
    final ceiling = _inputCeiling(request);
    final maxChars = (ceiling * fraction * 3 * 0.75).round();
    return _buildFallbackCandidate(
      request,
      system,
      level: fraction <= 0.5 ? 4 : 3,
      layer: 4,
      maxChars: maxChars,
      targetOverride: (request.plan.summaryTargetTokens * fraction)
          .round()
          .clamp(512, 12000)
          .toInt(),
    );
  }

  static _Candidate _buildFallbackCandidate(
    CompressionRunRequest request,
    List<Map<String, dynamic>> system, {
    required int level,
    required int layer,
    int maxChars = 0,
    int? targetOverride,
  }) {
    final source = request.renderSource(level, maxChars);
    final prompt = buildCompressionPrompt(
      CompressionPromptInput(
        templateId: request.templateId,
        sourceMaterial: source,
        locale: request.locale,
        targetTokens: _clampTarget(
          request,
          targetOverride ?? request.plan.summaryTargetTokens,
        ),
        rangeHasToolEvents: request.plan.rangeHasToolEvents,
        previousSummary: request.plan.previousCheckpointSummary,
        focus: request.focus,
        customTemplate: request.customTemplate,
      ),
    );
    return _Candidate(
      messages: <Map<String, dynamic>>[
        ...system,
        <String, dynamic>{'role': 'user', 'content': prompt.instruction},
      ],
      layer: layer,
      targetOverride: targetOverride,
      includeTools: false,
    );
  }

  static _Candidate _pickCandidate(
    List<_Candidate> candidates,
    int inputCeiling,
  ) {
    for (final candidate in candidates) {
      if (estimateApiMessagesTokens(candidate.messages) <= inputCeiling) {
        return candidate;
      }
    }
    return candidates.last;
  }

  static String _sourceNote(CompressionRunRequest request) {
    final keep = request.plan.effectiveKeepTurns;
    final buffer = StringBuffer()
      ..writeln(
        'The conversation history above, before this instruction, is the '
        'source material. Compress it into one hand-off summary.',
      )
      ..writeln(
        keep <= 0
            ? 'Every message above is inside the compressed range.'
            : 'The last $keep user turn(s) above are retained verbatim as '
                  'continuation context. Do not summarize them; everything '
                  'before them is the compressed range.',
      );
    if (request.plan.previousCheckpointSummary != null) {
      buffer.writeln(
        'Earlier messages were already condensed into the previous checkpoint '
        'summary supplied below. Treat that summary as authoritative for the '
        'older history and update it with newer material only.',
      );
    }
    return buffer.toString().trimRight();
  }

  static int? _thinkingBudgetFor(CompressionRunRequest request) {
    final key = '${request.config.id}::${request.modelId}';
    if (_thinkingUnsupportedModels.contains(key)) return null;
    return request.thinkingBudget;
  }

  static bool _isThinking400(ApiHttpException error) {
    if (error.statusCode != 400) return false;
    final lower = error.body.toLowerCase();
    return lower.contains('thinking') ||
        lower.contains('reasoning') ||
        lower.contains('budget') ||
        lower.contains('effort');
  }

  static Future<_AttemptResult> _sendOnce(
    CompressionRunRequest request, {
    required List<Map<String, dynamic>> messages,
    required int maxTokens,
    required int? thinkingBudget,
    required bool includeTools,
    void Function(String stage)? onStage,
  }) async {
    final content = StringBuffer();
    String? finishReason;
    String? streamError;
    var hasUsage = false;
    List<ToolCallInfo>? toolCalls;
    await for (final chunk in ChatApiService.sendMessageStream(
      config: request.config,
      modelId: request.modelId,
      messages: messages,
      thinkingBudget: thinkingBudget,
      maxTokens: maxTokens,
      tools: includeTools && request.toolDefs.isNotEmpty
          ? request.toolDefs
          : null,
      stream: true,
      requestId: request.requestId,
      sessionId: request.conversationId,
      allowContextTrim: false,
    )) {
      if (chunk.errorKind != null) {
        if (chunk.errorKind == 'transient_retry' ||
            chunk.errorKind == 'silent_interrupt_retry') {
          content.clear();
          finishReason = null;
          hasUsage = false;
          toolCalls = null;
          onStage?.call('retrying');
          continue;
        }
        streamError = chunk.errorKind.toString();
        break;
      }
      content.write(chunk.content);
      finishReason = chunk.finishReason ?? finishReason;
      if (chunk.hasUsage || chunk.usage != null) hasUsage = true;
      if (chunk.toolCalls != null && chunk.toolCalls!.isNotEmpty) {
        toolCalls = chunk.toolCalls;
      }
      if (chunk.isDone) break;
    }
    onStage?.call('validating');
    return _AttemptResult(
      content: content.toString(),
      finishReason: finishReason,
      hasUsage: hasUsage,
      toolCalls: toolCalls,
      errorKind: streamError,
    );
  }
}

class _Candidate {
  const _Candidate({
    required this.messages,
    required this.layer,
    this.targetOverride,
    this.includeTools = true,
  });

  final List<Map<String, dynamic>> messages;
  final int layer;
  final int? targetOverride;

  /// Only the cache-friendly full-prefix layer advertises tools. Flattened
  /// source-material layers use the textual tool record instead; sending the
  /// schema would let the model try a tool call on a summarization request.
  final bool includeTools;
}

class _AttemptResult {
  const _AttemptResult({
    required this.content,
    required this.finishReason,
    required this.hasUsage,
    required this.toolCalls,
    this.errorKind,
  });

  final String content;
  final String? finishReason;
  final bool hasUsage;
  final List<ToolCallInfo>? toolCalls;
  final String? errorKind;
}
