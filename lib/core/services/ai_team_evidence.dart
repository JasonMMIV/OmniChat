import 'dart:math' as math;

import '../models/message_usage.dart';
import '../models/token_usage.dart';
import 'agent/compaction/context_trim.dart';
import 'agent/subagent.dart';
import 'api/chat_stream_chunk.dart';
import 'chat/todo_models.dart';
import 'tools/tool_evidence.dart';
import 'tools/tool_result_caps.dart';

export 'tools/tool_evidence.dart'
    show
        escapeToolEvidenceText,
        formatCompactToolArguments,
        truncateHeadTailSurrogateSafe,
        truncatePrefixSurrogateSafe;

/// Maximum length of a tool result persisted in `aiTeamProposalsJson` for UI
/// inspection. Kept separate from [aiTeamMemoryToolResultMaxChars] so storage
/// stays bounded without blinding downstream critic/aggregator models.
const int aiTeamUiToolResultMaxChars = 2000;

/// Maximum length retained in memory per tool result during an AI Team run.
const int aiTeamMemoryToolResultMaxChars = ToolResultCaps.capThresholdChars;

/// Default total character budget across all `<tool_evidence>` blocks passed
/// into a single downstream critic or aggregator request.
const int aiTeamDefaultTotalEvidenceBudgetChars =
    toolEvidenceDefaultTotalBudgetChars;

/// Default per-call character cap when rendering a tool result into
/// `<tool_evidence>`.
const int aiTeamDefaultPerCallResultChars =
    toolEvidenceDefaultPerCallResultChars;

/// Minimum result snippet size before water-filling degrades a call to an
/// omitted-index entry.
const int aiTeamMinResultBudgetChars = toolEvidenceMinResultBudgetChars;

/// Maximum length for formatted tool call arguments inside `<tool_evidence>`.
const int aiTeamMaxArgumentsChars = toolEvidenceMaxArgumentsChars;

/// Maximum length for any single string argument value before compacting.
const int aiTeamMaxArgValueChars = toolEvidenceMaxArgValueChars;

/// Tools whose log-only / UI-only payloads add noise rather than factual
/// evidence for downstream models.
const Set<String> aiTeamExcludedEvidenceTools = <String>{
  todoToolName,
  'workspace_snapshot',
  delegateSubagentToolName,
};

/// Full in-memory record of a tool call & result executed during an AI Team
/// proposer or critic step.
typedef AiTeamToolEvidence = ToolEvidenceEntry;

/// Completed output of one proposer or critic step in an AI Team run.
class AiTeamStepOutput {
  const AiTeamStepOutput({
    required this.providerKey,
    required this.modelId,
    required this.label,
    required this.content,
    required this.reasoning,
    required this.uiToolCalls,
    required this.evidenceCalls,
    this.usage = const TokenUsage(),
  });

  final String providerKey;
  final String modelId;
  final String label;
  final String content;
  final String reasoning;

  /// UI-safe tool call entries (results capped at [aiTeamUiToolResultMaxChars])
  /// persisted in `aiTeamProposalsJson`.
  final List<Map<String, dynamic>> uiToolCalls;

  /// Full in-memory tool evidence (results capped at
  /// [aiTeamMemoryToolResultMaxChars]) shared with downstream critics and the
  /// aggregator. Never persisted to `aiTeamProposalsJson`.
  final List<AiTeamToolEvidence> evidenceCalls;

  /// Token usage reported by this step's transport. Multi-round (tool) steps
  /// carry the run's cumulative total; callers fold it into the message's
  /// helper-token bucket, never into `promptTokens`.
  final TokenUsage usage;

  MessageUsage? get messageUsage => usage.messageUsage;

  Map<String, dynamic> toPersistedProposalJson() => <String, dynamic>{
    'providerKey': providerKey,
    'modelId': modelId,
    'content': content,
    'reasoning': reasoning,
    'toolCalls': uiToolCalls,
    'label': label,
  };
}

/// Token total for one AI Team step. Providers may fill `totalTokens` or only
/// the prompt/completion split, so the fallback matches the terminal
/// contract used by the agent loop.
int aiTeamStepTokens(AiTeamStepOutput step) {
  final usage = step.usage;
  return usage.totalTokens > 0
      ? usage.totalTokens
      : usage.promptTokens + usage.completionTokens;
}

/// Summed token total for the whole proposal/critic phase.
///
/// These are helper tokens: callers fold them into the message's `totalTokens`
/// (cost) but never into `promptTokens` — the context ring stays anchored to
/// the aggregator's prompt.
int aiTeamProposerTokens(Iterable<AiTeamStepOutput> steps) =>
    steps.fold(0, (sum, step) => sum + aiTeamStepTokens(step));

/// Aggregated proposer/critic usage/provenance. Steps that only reported
/// integer tokens degrade the aggregate to unknown (fail-closed).
MessageUsage? aiTeamProposerUsage(Iterable<AiTeamStepOutput> steps) {
  MessageUsage? total;
  for (final step in steps) {
    final tokens = aiTeamStepTokens(step);
    var part = step.usage.messageUsage;
    if (part == null && tokens > 0) {
      final uncached = step.usage.promptTokens > step.usage.cachedTokens
          ? step.usage.promptTokens - step.usage.cachedTokens
          : 0;
      part = MessageUsage.unknown(
        inputTokens: uncached,
        outputTokens: step.usage.completionTokens,
        cacheReadTokens: step.usage.cachedTokens,
      );
    }
    total = MessageUsage.accumulate(total, part);
  }
  return total;
}

class _MutableToolEntry {
  _MutableToolEntry({
    required this.id,
    required this.name,
    required this.arguments,
  });

  final String id;
  String name;
  Map<String, dynamic> arguments;
  String? uiResult;
  String? fullResult;
}

/// Stream accumulator for a single AI Team proposer or critic step.
///
/// Tracks client-executed tool rounds in stream order so:
/// 1. Pre-tool preambles are dropped once the client tool round completes
///    (fixing preamble pollution without racing `AgentLoopHooks.onRoundEnd`),
///    while keeping a fallback to the last non-empty preamble if the final round
///    produces empty text.
/// 2. Provider-native server tool calls (`execute == false`) and result-only
///    citation chunks (`builtin_search`, `builtin_web_fetch`) are captured in
///    both UI and evidence lists without resetting the final answer text.
/// 3. L1 stream retries (`chunk.errorKind != null`) reset only the current
///    in-flight round while preserving completed earlier rounds.
class AiTeamStepAccumulator {
  final StringBuffer _currentRoundContent = StringBuffer();
  String _lastNonEmptyPreamble = '';
  final StringBuffer _completedReasoning = StringBuffer();
  final StringBuffer _currentRoundReasoning = StringBuffer();
  DateTime? reasoningStartAt;

  final List<_MutableToolEntry> _entries = <_MutableToolEntry>[];
  int _currentRoundToolStartIndex = 0;
  final Map<String, int> _pendingClientToolCounts = <String, int>{};
  int _pendingAnonymousClientTools = 0;
  TokenUsage _completedUsage = const TokenUsage();
  TokenUsage _currentUsage = const TokenUsage();
  int _completedMaxTotalTokens = 0;
  int _maxTotalTokens = 0;

  String get liveContent => _currentRoundContent.toString();

  String get liveReasoning {
    final completed = _completedReasoning.toString();
    final current = _currentRoundReasoning.toString();
    if (completed.isEmpty) return current;
    if (current.isEmpty) return completed;
    return '$completed\n\n$current';
  }

  void addChunk(ChatStreamChunk chunk) {
    if (chunk.errorKind != null) {
      _currentRoundContent.clear();
      _currentRoundReasoning.clear();
      if (_entries.length > _currentRoundToolStartIndex) {
        _entries.removeRange(_currentRoundToolStartIndex, _entries.length);
      }
      _pendingClientToolCounts.clear();
      _pendingAnonymousClientTools = 0;
      // A discarded retry attempt must only reset the current in-flight round;
      // already completed tool rounds stay banked.
      _currentUsage = const TokenUsage();
      _maxTotalTokens = 0;
      return;
    }

    if (chunk.usage != null) {
      if (chunk.isDone) {
        // The orchestrator's released terminal carries the whole-run
        // accumulated usage. Treat it as authoritative so completed tool
        // rounds are not counted twice via _completedUsage.
        _completedUsage = const TokenUsage();
        _completedMaxTotalTokens = 0;
        _currentUsage = chunk.usage!;
      } else {
        _currentUsage = _currentUsage.merge(chunk.usage!);
      }
    }
    if (chunk.totalTokens > _maxTotalTokens) {
      _maxTotalTokens = chunk.totalTokens;
    }

    if (chunk.content.isNotEmpty) {
      _currentRoundContent.write(chunk.content);
    }
    if ((chunk.reasoning ?? '').isNotEmpty) {
      _currentRoundReasoning.write(chunk.reasoning);
      reasoningStartAt ??= DateTime.now();
    }

    final toolCalls = chunk.toolCalls;
    if (toolCalls != null && toolCalls.isNotEmpty) {
      for (final tc in toolCalls) {
        _upsertCall(
          id: tc.id,
          name: tc.name,
          arguments: tc.arguments,
          isClientCall: tc.execute,
        );
        if (tc.execute) {
          if (tc.id.isNotEmpty) {
            _pendingClientToolCounts[tc.id] =
                (_pendingClientToolCounts[tc.id] ?? 0) + 1;
          } else {
            _pendingAnonymousClientTools++;
          }
        }
      }
    }

    final toolResults = chunk.toolResults;
    if (toolResults != null && toolResults.isNotEmpty) {
      var matchedClientTool = false;
      for (final tr in toolResults) {
        final uiRes = truncatePrefixSurrogateSafe(
          tr.content,
          aiTeamUiToolResultMaxChars,
        );
        final fullRes = truncateHeadTailSurrogateSafe(
          tr.content,
          aiTeamMemoryToolResultMaxChars,
        );
        _upsertResult(
          id: tr.id,
          name: tr.name,
          arguments: tr.arguments,
          uiResult: uiRes,
          fullResult: fullRes,
        );
        if (tr.id.isNotEmpty) {
          final pendingCount = _pendingClientToolCounts[tr.id] ?? 0;
          if (pendingCount > 0) {
            if (pendingCount == 1) {
              _pendingClientToolCounts.remove(tr.id);
            } else {
              _pendingClientToolCounts[tr.id] = pendingCount - 1;
            }
            matchedClientTool = true;
          }
        } else if (_pendingAnonymousClientTools > 0) {
          _pendingAnonymousClientTools--;
          matchedClientTool = true;
        }
      }

      if (matchedClientTool &&
          _pendingClientToolCounts.isEmpty &&
          _pendingAnonymousClientTools == 0) {
        _completeClientToolRound();
      }
    }
  }

  void _upsertCall({
    required String id,
    required String name,
    required Map<String, dynamic> arguments,
    required bool isClientCall,
  }) {
    if (!isClientCall && id.isNotEmpty) {
      for (var i = _currentRoundToolStartIndex; i < _entries.length; i++) {
        final existing = _entries[i];
        if (existing.id != id) continue;
        if (existing.name.isEmpty && name.isNotEmpty) {
          existing.name = name;
        }
        if (existing.arguments.isEmpty && arguments.isNotEmpty) {
          existing.arguments = Map<String, dynamic>.from(arguments);
        }
        return;
      }
    }
    _entries.add(
      _MutableToolEntry(
        id: id,
        name: name,
        arguments: Map<String, dynamic>.from(arguments),
      ),
    );
  }

  void _upsertResult({
    required String id,
    required String name,
    required Map<String, dynamic> arguments,
    required String uiResult,
    required String fullResult,
  }) {
    if (id.isNotEmpty) {
      // 1. Prefer the earliest unresolved call in the current round.
      var targetIdx = -1;
      for (var i = _currentRoundToolStartIndex; i < _entries.length; i++) {
        final e = _entries[i];
        if (e.id == id && e.fullResult == null) {
          targetIdx = i;
          break;
        }
      }
      // 2. Otherwise update the latest entry with this id in the current round
      // (supports progressive server-tool emissions such as Gemini citations).
      if (targetIdx == -1) {
        for (
          var i = _entries.length - 1;
          i >= _currentRoundToolStartIndex;
          i--
        ) {
          if (_entries[i].id == id) {
            targetIdx = i;
            break;
          }
        }
      }
      if (targetIdx != -1) {
        final existing = _entries[targetIdx];
        if (existing.name.isEmpty && name.isNotEmpty) {
          existing.name = name;
        }
        if (existing.arguments.isEmpty && arguments.isNotEmpty) {
          existing.arguments = Map<String, dynamic>.from(arguments);
        }
        existing.uiResult = uiResult;
        existing.fullResult = fullResult;
        return;
      }
      _entries.add(
        _MutableToolEntry(
            id: id,
            name: name,
            arguments: Map<String, dynamic>.from(arguments),
          )
          ..uiResult = uiResult
          ..fullResult = fullResult,
      );
      return;
    }

    // Empty-id result: pair with the first unresolved empty-id entry in the
    // current round matching name (or any unresolved empty-id entry).
    var targetIdx = -1;
    for (var i = _currentRoundToolStartIndex; i < _entries.length; i++) {
      final e = _entries[i];
      if (e.id.isEmpty && e.fullResult == null && e.name == name) {
        targetIdx = i;
        break;
      }
    }
    if (targetIdx == -1) {
      for (var i = _currentRoundToolStartIndex; i < _entries.length; i++) {
        final e = _entries[i];
        if (e.id.isEmpty && e.fullResult == null) {
          targetIdx = i;
          break;
        }
      }
    }
    if (targetIdx != -1) {
      final existing = _entries[targetIdx];
      if (existing.arguments.isEmpty && arguments.isNotEmpty) {
        existing.arguments = Map<String, dynamic>.from(arguments);
      }
      existing.uiResult = uiResult;
      existing.fullResult = fullResult;
      return;
    }

    _entries.add(
      _MutableToolEntry(
          id: id,
          name: name,
          arguments: Map<String, dynamic>.from(arguments),
        )
        ..uiResult = uiResult
        ..fullResult = fullResult,
    );
  }

  void _completeClientToolRound() {
    _completedUsage = _completedUsage.accumulate(_currentUsage);
    _currentUsage = const TokenUsage();
    if (_maxTotalTokens > _completedMaxTotalTokens) {
      _completedMaxTotalTokens = _maxTotalTokens;
    }
    _maxTotalTokens = 0;
    final roundText = _currentRoundContent.toString();
    if (roundText.trim().isNotEmpty) {
      _lastNonEmptyPreamble = roundText;
    }
    _currentRoundContent.clear();

    final roundReasoning = _currentRoundReasoning.toString();
    if (roundReasoning.isNotEmpty) {
      if (_completedReasoning.isNotEmpty) {
        _completedReasoning.write('\n\n');
      }
      _completedReasoning.write(roundReasoning);
      _currentRoundReasoning.clear();
    }
    _currentRoundToolStartIndex = _entries.length;
  }

  /// Token usage reported by this step's transport.
  ///
  /// `AgentOrchestrator` holds every tool-round terminal and releases exactly
  /// one, so the last snapshot is the step's cumulative usage. The released
  /// terminal carries the cumulative total in `totalTokens` (sum of per-round
  /// maxima) while `usage.totalTokens` is the last round only — take the
  /// larger of the two so multi-round (tool) steps are not undercounted.
  TokenUsage get usage {
    // The released terminal's chunk `totalTokens` is the run's cumulative
    // total; `usage.totalTokens` is the last round only. Prefer the larger.
    final combined = _completedUsage.accumulate(_currentUsage);
    final total = math.max(
      math.max(_completedMaxTotalTokens, _maxTotalTokens),
      combined.totalTokens,
    );
    if (total == combined.totalTokens) return combined;
    return TokenUsage(
      promptTokens: combined.promptTokens,
      completionTokens: combined.completionTokens,
      cachedTokens: combined.cachedTokens,
      totalTokens: total,
      subagentTokens: combined.subagentTokens,
      messageUsage: combined.messageUsage,
    );
  }

  AiTeamStepOutput buildOutput({
    required String providerKey,
    required String modelId,
    required String label,
  }) {
    final current = _currentRoundContent.toString();
    final content = current.trim().isNotEmpty ? current : _lastNonEmptyPreamble;

    final uiToolCalls = <Map<String, dynamic>>[
      for (final e in _entries)
        <String, dynamic>{
          'id': e.id,
          'name': e.name,
          'arguments': e.arguments,
          if (e.uiResult != null) 'result': e.uiResult,
        },
    ];

    final evidenceCalls = <AiTeamToolEvidence>[
      for (final e in _entries)
        AiTeamToolEvidence(
          id: e.id,
          name: e.name,
          arguments: e.arguments,
          result: e.fullResult,
        ),
    ];

    return AiTeamStepOutput(
      providerKey: providerKey,
      modelId: modelId,
      label: label,
      content: content,
      reasoning: liveReasoning,
      uiToolCalls: uiToolCalls,
      evidenceCalls: evidenceCalls,
      usage: usage,
    );
  }
}

/// Computes the total `<tool_evidence>` character budget allowed for a
/// downstream model based on its context window and existing prompt size.
int resolveAiTeamEvidenceTotalBudgetChars({
  int? targetContextWindowTokens,
  int existingMessagesTokens = 0,
  int maxBudgetChars = aiTeamDefaultTotalEvidenceBudgetChars,
}) => resolveToolEvidenceTotalBudgetChars(
  targetContextWindowTokens: targetContextWindowTokens,
  existingMessagesTokens: existingMessagesTokens,
  maxBudgetChars: maxBudgetChars,
);

/// Renders bounded `<tool_evidence>` blocks for each step in [steps], ensuring
/// the sum of character lengths across all returned blocks is at most
/// [totalBudgetChars].
List<String> buildStepEvidenceBlocks({
  required List<({String sourceLabel, List<AiTeamToolEvidence> calls})> steps,
  required int totalBudgetChars,
  int perCallResultCap = aiTeamDefaultPerCallResultChars,
}) => buildToolEvidenceBlocks(
  steps: steps,
  totalBudgetChars: totalBudgetChars,
  perCallResultCap: perCallResultCap,
  excludedTools: aiTeamExcludedEvidenceTools,
  resultTransform: (toolName, rawResult) => toolName == spawnSubagentToolName
      ? replaceSubagentImageMarkers(rawResult)
      : rawResult,
);

/// Pure-Dart message assembler for AI Team proposers, chain critics, and
/// aggregators.
class AiTeamMessageBuilder {
  AiTeamMessageBuilder._();

  /// Clone [baseApiMessages] and append [proposalSystemPrompt] to the system
  /// message (or insert one at index 0).
  static List<Map<String, dynamic>> cloneForProposer(
    List<Map<String, dynamic>> baseApiMessages,
    String proposalSystemPrompt,
  ) {
    final cloned = baseApiMessages
        .map((m) => Map<String, dynamic>.from(m))
        .toList(growable: true);

    if (cloned.isNotEmpty && cloned[0]['role'] == 'system') {
      final existingSystem = cloned[0]['content'] as String? ?? '';
      cloned[0] = Map<String, dynamic>.from(cloned[0]);
      cloned[0]['content'] = '$existingSystem\n\n=====\n$proposalSystemPrompt';
    } else {
      cloned.insert(0, {'role': 'system', 'content': proposalSystemPrompt});
    }

    return cloned;
  }

  /// Build Parallel MoA aggregator messages: append [aggregatorSystemPrompt] to
  /// system message, inject non-empty proposals (with optional `<tool_evidence>`
  /// blocks) after the last user message, and end with [aggregatorUserPrompt].
  static List<Map<String, dynamic>> buildParallelAggregatorMessages({
    required List<Map<String, dynamic>> baseApiMessages,
    required List<AiTeamStepOutput> proposals,
    required String aggregatorSystemPrompt,
    required String aggregatorUserPrompt,
    bool shareToolResults = true,
    int? targetContextWindowTokens,
    int? totalEvidenceBudgetChars,
  }) {
    final cloned = baseApiMessages
        .map((m) => Map<String, dynamic>.from(m))
        .toList(growable: true);

    if (cloned.isNotEmpty && cloned[0]['role'] == 'system') {
      final existingSystem = cloned[0]['content'] as String? ?? '';
      cloned[0] = Map<String, dynamic>.from(cloned[0]);
      cloned[0]['content'] =
          '$existingSystem\n\n=====\n$aggregatorSystemPrompt';
    } else {
      cloned.insert(0, {'role': 'system', 'content': aggregatorSystemPrompt});
    }

    final validEntries = <(int origIdx, AiTeamStepOutput step)>[];
    for (var i = 0; i < proposals.length; i++) {
      if (proposals[i].content.trim().isEmpty) continue;
      validEntries.add((i, proposals[i]));
    }

    var evidenceBlocks = List<String>.filled(validEntries.length, '');
    if (shareToolResults && validEntries.isNotEmpty) {
      final baseTokens =
          estimateMessagesTokensIgnoringBase64(cloned) +
          estimateTextTokens(aggregatorUserPrompt) +
          validEntries.fold<int>(
            0,
            (sum, e) => sum + estimateTextTokens(e.$2.content),
          );
      final budget =
          totalEvidenceBudgetChars ??
          resolveAiTeamEvidenceTotalBudgetChars(
            targetContextWindowTokens: targetContextWindowTokens,
            existingMessagesTokens: baseTokens,
          );
      evidenceBlocks = buildStepEvidenceBlocks(
        steps: [
          for (final entry in validEntries)
            (
              sourceLabel:
                  'Proposal ${entry.$1 + 1} (${entry.$2.providerKey}/${entry.$2.modelId})',
              calls: entry.$2.evidenceCalls,
            ),
        ],
        totalBudgetChars: budget,
      );
    }

    int lastUserIdx = -1;
    for (var i = cloned.length - 1; i >= 0; i--) {
      if (cloned[i]['role'] == 'user') {
        lastUserIdx = i;
        break;
      }
    }

    final proposalMessages = <Map<String, dynamic>>[];
    for (var k = 0; k < validEntries.length; k++) {
      final (origIdx, step) = validEntries[k];
      final block = evidenceBlocks[k];
      final body = block.isEmpty ? step.content : '${step.content}\n\n$block';
      proposalMessages.add({
        'role': 'assistant',
        'content':
            '=== Proposal ${origIdx + 1} (${step.providerKey}/${step.modelId}) ===\n$body',
      });
    }

    if (proposalMessages.isNotEmpty) {
      if (lastUserIdx >= 0) {
        cloned.insertAll(lastUserIdx + 1, proposalMessages);
      } else {
        cloned.addAll(proposalMessages);
      }
      // Append a trailing user message so the last role is 'user'.
      // Required by Mistral API which rejects assistant as the last message.
      cloned.add({'role': 'user', 'content': aggregatorUserPrompt});
    }

    return cloned;
  }

  /// Build Chain CMoA critic messages: append proposer + prior critic outputs
  /// (with optional `<tool_evidence>` blocks) interleaved with [criticPrompt].
  static List<Map<String, dynamic>> buildChainCriticMessages({
    required List<Map<String, dynamic>> baseApiMessages,
    required List<AiTeamStepOutput> steps,
    required String criticPrompt,
    bool shareToolResults = true,
    int? targetContextWindowTokens,
    int? totalEvidenceBudgetChars,
  }) {
    final cloned = baseApiMessages
        .map((m) => Map<String, dynamic>.from(m))
        .toList(growable: true);

    final validEntries = <(int origIdx, AiTeamStepOutput step)>[];
    for (var i = 0; i < steps.length; i++) {
      if (steps[i].content.trim().isEmpty) continue;
      validEntries.add((i, steps[i]));
    }

    var evidenceBlocks = List<String>.filled(validEntries.length, '');
    if (shareToolResults && validEntries.isNotEmpty) {
      final baseTokens =
          estimateMessagesTokensIgnoringBase64(cloned) +
          validEntries.fold<int>(
            0,
            (sum, e) =>
                sum +
                estimateTextTokens(e.$2.content) +
                estimateTextTokens(criticPrompt),
          );
      final budget =
          totalEvidenceBudgetChars ??
          resolveAiTeamEvidenceTotalBudgetChars(
            targetContextWindowTokens: targetContextWindowTokens,
            existingMessagesTokens: baseTokens,
          );
      evidenceBlocks = buildStepEvidenceBlocks(
        steps: [
          for (final entry in validEntries)
            (
              sourceLabel:
                  '${entry.$1 == 0 ? 'Proposer' : 'Critic ${entry.$1}'} (${entry.$2.providerKey}/${entry.$2.modelId})',
              calls: entry.$2.evidenceCalls,
            ),
        ],
        totalBudgetChars: budget,
      );
    }

    for (var k = 0; k < validEntries.length; k++) {
      final (_, step) = validEntries[k];
      final block = evidenceBlocks[k];
      final body = block.isEmpty ? step.content : '${step.content}\n\n$block';
      cloned.add({'role': 'assistant', 'content': body});
      cloned.add({'role': 'user', 'content': criticPrompt});
    }

    return cloned;
  }

  /// Build Chain CMoA aggregator messages: append proposer + critic outputs
  /// (with optional `<tool_evidence>` blocks) and final [aggregatorPrompt].
  static List<Map<String, dynamic>> buildChainAggregatorMessages({
    required List<Map<String, dynamic>> baseApiMessages,
    required List<AiTeamStepOutput> steps,
    required String criticPrompt,
    required String aggregatorPrompt,
    bool shareToolResults = true,
    int? targetContextWindowTokens,
    int? totalEvidenceBudgetChars,
  }) {
    final cloned = baseApiMessages
        .map((m) => Map<String, dynamic>.from(m))
        .toList(growable: true);

    final validEntries = <(int origIdx, AiTeamStepOutput step)>[];
    for (var i = 0; i < steps.length; i++) {
      if (steps[i].content.trim().isEmpty) continue;
      validEntries.add((i, steps[i]));
    }

    var evidenceBlocks = List<String>.filled(validEntries.length, '');
    if (shareToolResults && validEntries.isNotEmpty) {
      final baseTokens =
          estimateMessagesTokensIgnoringBase64(cloned) +
          estimateTextTokens(aggregatorPrompt) +
          validEntries.fold<int>(
            0,
            (sum, e) => sum + estimateTextTokens(e.$2.content),
          ) +
          math.max(0, validEntries.length - 1) *
              estimateTextTokens(criticPrompt);
      final budget =
          totalEvidenceBudgetChars ??
          resolveAiTeamEvidenceTotalBudgetChars(
            targetContextWindowTokens: targetContextWindowTokens,
            existingMessagesTokens: baseTokens,
          );
      evidenceBlocks = buildStepEvidenceBlocks(
        steps: [
          for (final entry in validEntries)
            (
              sourceLabel:
                  '${entry.$1 == 0 ? 'Proposer' : 'Critic ${entry.$1}'} (${entry.$2.providerKey}/${entry.$2.modelId})',
              calls: entry.$2.evidenceCalls,
            ),
        ],
        totalBudgetChars: budget,
      );
    }

    for (var k = 0; k < validEntries.length; k++) {
      final (_, step) = validEntries[k];
      final block = evidenceBlocks[k];
      final body = block.isEmpty ? step.content : '${step.content}\n\n$block';
      cloned.add({'role': 'assistant', 'content': body});
      if (k < validEntries.length - 1) {
        cloned.add({'role': 'user', 'content': criticPrompt});
      }
    }

    cloned.add({'role': 'user', 'content': aggregatorPrompt});

    return cloned;
  }
}
