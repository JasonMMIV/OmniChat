/// Answer Review v2 — pure review-phase logic (`docs/answer_review_v2_plan.md`).
///
/// Everything here is pure Dart (no I/O, no transport): the
/// [AgentOrchestrator] drives the review / revision transport rounds and uses
/// these helpers for the gate, message shaping, config resolution, verdict
/// parsing, and hybrid patch-first revision application. Review / revision
/// messages live in memory only — they are never persisted into the
/// conversation history.
library;

import 'dart:convert';

import 'dart:developer' as developer;

import '../../models/answer_review.dart';
import '../../providers/settings_provider.dart';
import '../file/edit_matchers.dart';
import 'compaction/context_trim.dart';
import 'subagent_context.dart';
import 'subagent_profiles.dart';

export '../../models/answer_review.dart'
    show
        ReviewIssue,
        kDefaultAnswerReviewPrompt,
        buildDefaultAnswerReviewPrompt;

// ---------------------------------------------------------------------------
// Constants (§4.4 / §7 — centralized so soak runs can tune them)
// ---------------------------------------------------------------------------

/// Smart gate: an answer this long is always worth reviewing.
const int kAnswerReviewSmartLongAnswerChars = 600;

/// Smart gate: below the long-answer threshold, a numbered answer (>= 2
/// numbers or a percentage) of at least this length is reviewed.
const int kAnswerReviewSmartNumberedAnswerChars = 200;

/// Hard cap on the raw review response we are willing to parse.
const int kAnswerReviewMaxRawChars = 20000;

/// At most this many issues are parsed from a verdict (§7.2).
const int kAnswerReviewMaxIssues = 6;

const int kAnswerReviewMaxLocationChars = 200;
const int kAnswerReviewMaxProblemChars = 300;
const int kAnswerReviewMaxFixChars = 300;

/// Detects raw tool-call syntax that some providers/models emit as *content*
/// instead of a structured `tool_calls` entry. The revision loop declares the
/// same tools as the main run, so markup in the final text is malformed output:
/// keep the original draft rather than replacing the answer with markup.
bool containsToolCallMarkup(String text) {
  if (text.isEmpty) return false;
  final lower = text.toLowerCase();
  return lower.contains('<tool_call') ||
      lower.contains('</tool_call>') ||
      lower.contains('<function=') ||
      lower.contains('<parameter=') ||
      lower.contains('<function_call') ||
      lower.contains('<|tool_call|>') ||
      lower.contains('<|python_tag|>') ||
      lower.contains('dsml') ||
      (lower.contains('<|') &&
          (lower.contains('tool') || lower.contains('function'))) ||
      text.contains('｜｜DSML｜｜');
}

/// `ChatStreamChunk.reviewPhase` values (§8.1).
///
/// `reviewed` is emitted once the verdict is known (PASS, REVISE and
/// fail-open all emit it) so the card can render the result instead of only
/// seeing the transient chip disappear.
const String kReviewPhaseReviewing = AnswerReviewPhase.reviewing;
const String kReviewPhaseReviewed = AnswerReviewPhase.reviewed;
const String kReviewPhaseRevising = AnswerReviewPhase.revising;
const String kReviewPhaseRevisionFailed = AnswerReviewPhase.revisionFailed;

/// Extra-body keys stripped by [sanitizeReviewExtraBody].
///
/// In Answer Review v2, the same-model path preserves `extraBody` verbatim to
/// keep prompt-cache prefixes intact, while the cross-model path sends
/// `extraBody: null`. This constant and helper remain for explicit sanitization
/// where tool/request-shape overrides must be removed.
const Set<String> kAnswerReviewStrippedExtraBodyKeys = <String>{
  'tools',
  'tool_choice',
  'functions',
  'function_call',
  'parallel_tool_calls',
  'tool_config',
  'tools_config',
  'web_search_options',
  'web_search',
  'search',
  'stream',
  'model',
  'messages',
  'input',
};

// ---------------------------------------------------------------------------
// Config & Per-Run Dedup Signals
// ---------------------------------------------------------------------------

/// Per-run signals collected during the main agent loop for Option 4B
/// `smart`-mode deduplication (Answer Review v2).
class AnswerReviewTurnSignals {
  AnswerReviewTurnSignals({
    this.auditSubagentCompleted = false,
    this.skillDisablesSelfReview = false,
  });

  /// True when an audit/reviewer subagent finished successfully in this run.
  bool auditSubagentCompleted;

  /// True when a loaded skill in this turn explicitly declared
  /// `self-review: false` (or `disable-self-review: true`).
  bool skillDisablesSelfReview;
}

const Set<String> _kAuditSubagentTokens = <String>{
  'review',
  'reviewer',
  'reviewers',
  'reviewing',
  'audit',
  'auditor',
  'auditors',
  'auditing',
  'verifier',
  'verifiers',
};

final RegExp _kCamelBoundaryLowerUpper = RegExp(r'([a-z])([A-Z])');
final RegExp _kCamelBoundaryAcronym = RegExp(r'([A-Z]+)([A-Z][a-z])');
final RegExp _kNonAlphaTokenSplit = RegExp(r'[^a-zA-Z]+');

bool _matchesAuditKeyword(String raw) {
  if (raw.contains('審查') ||
      raw.contains('審核') ||
      raw.contains('审查') ||
      raw.contains('审核')) {
    return true;
  }
  final spaced = raw
      .replaceAllMapped(_kCamelBoundaryLowerUpper, (m) => '${m[1]} ${m[2]}')
      .replaceAllMapped(_kCamelBoundaryAcronym, (m) => '${m[1]} ${m[2]}');
  for (final token in spaced.split(_kNonAlphaTokenSplit)) {
    if (token.isEmpty) continue;
    if (_kAuditSubagentTokens.contains(token.toLowerCase())) {
      return true;
    }
  }
  return false;
}

/// Returns true when a subagent profile/role represents an audit/review helper.
bool isAuditSubagentIdentifier({
  String? profileId,
  String? profileName,
  String? role,
}) {
  final id = (profileId ?? '').trim();
  if (id.toLowerCase() == 'reviewer') return true;
  if (id.isNotEmpty && _matchesAuditKeyword(id)) return true;
  final name = (profileName ?? '').trim();
  if (name.isNotEmpty && _matchesAuditKeyword(name)) return true;
  final r = (role ?? '').trim();
  if (r.isNotEmpty && _matchesAuditKeyword(r)) return true;
  return false;
}

/// Per-run configuration for the answer-review phase. The driver
/// ([AgentOrchestrator.run]) takes one of these; every other call site keeps
/// the default ([AnswerReviewConfig.off]) so AI Team / voice paths never
/// review (§5.2 invariant 11).
class AnswerReviewConfig {
  const AnswerReviewConfig({
    this.mode = AnswerReviewMode.off,
    this.reviewTimeout,
    this.maxReviewTokens,
    this.reviewerConfig,
    this.reviewerModelId,
    this.customReviewPrompt,
    this.thinkingEnabled = true,
    this.reviewThinkingBudget,
    this.reviewerContextWindowTokens,
    this.workspacePath,
    this.turnSignals,
  });

  const AnswerReviewConfig.off() : this();

  final AnswerReviewMode mode;

  /// Optional wall-clock cap on the internal review / revision work. `null`
  /// (default) means no deadline. For review it caps the collected verdict
  /// response; for revision it caps the WHOLE multi-round agent loop (tool
  /// execution included), not each transport request. The round runs until
  /// the cap, the transport completes, or the user cancels (`cancelStreaming`
  /// cancels the `_review` request id). A configured timeout cancels the
  /// inner subscription and the run fail-opens with the original draft (§5.1
  /// timeout semantics).
  final Duration? reviewTimeout;

  /// Optional output cap for the verdict request only. `null` (default)
  /// sends no `max_tokens` at all, so always-thinking models can spend the
  /// reasoning tokens they need before emitting the verdict (Agnes
  /// burned a 1200-token cap entirely on reasoning and returned an empty
  /// body). The revision call always keeps the main run's `maxTokens` — it
  /// rewrites or patches the answer and must not be truncated by a verdict
  /// budget.
  final int? maxReviewTokens;

  final ProviderConfig? reviewerConfig;
  final String? reviewerModelId;

  /// Optional user-customized self-review prompt from Default Model settings.
  final String? customReviewPrompt;

  /// Whether thinking is enabled during the review round (default `true`,
  /// following the conversation's thinking budget; `false` forces `0`).
  final bool thinkingEnabled;

  /// Single-source resolved review thinking budget computed via
  /// `SettingsProvider.answerReviewThinkingBudgetFor` when constructed by
  /// [resolveAnswerReviewConfig]. When `null`, orchestrator falls back to
  /// `thinkingEnabled ? mainThinkingBudget : 0`.
  final int? reviewThinkingBudget;

  /// Resolved context window of [reviewerConfig]/[reviewerModelId] when using
  /// a cross-model reviewer, used to size `<parent_conversation>`/`<tool_evidence>`.
  final int? reviewerContextWindowTokens;

  /// Workspace path for `[superseded]` detection in cross-model context
  /// projection.
  final String? workspacePath;

  /// Per-run dedup signals (Option 4B) observed during the main turn.
  final AnswerReviewTurnSignals? turnSignals;

  bool get enabled => mode != AnswerReviewMode.off;
}

/// Resolves per-run [AnswerReviewConfig] from [SettingsProvider] using a single
/// source of truth for mode gating, reviewer validation/fallback, context
/// window lookup, and [SettingsProvider.answerReviewThinkingBudgetFor].
Future<AnswerReviewConfig> resolveAnswerReviewConfig({
  required SettingsProvider settings,
  required bool enableAnswerReview,
  required bool streamOutput,
  required String mainProviderKey,
  required String mainModelId,
  int? assistantThinkingBudget,
  String? workspacePath,
  AnswerReviewTurnSignals? turnSignals,
  required Future<int?> Function(String providerKey, String modelId)
  resolveContextWindow,
  void Function(String providerKey, String modelId)? onReviewerUnavailable,
}) async {
  final mode = settings.answerReviewMode;
  if (!enableAnswerReview || !streamOutput || mode == AnswerReviewMode.off) {
    return const AnswerReviewConfig.off();
  }

  ProviderConfig? resolvedReviewerConfig;
  String? resolvedReviewerModelId;
  int? resolvedReviewerWindow;
  final revProviderKey = settings.answerReviewModelProvider?.trim();
  final revModelId = settings.answerReviewModelId?.trim();
  if (revProviderKey != null &&
      revProviderKey.isNotEmpty &&
      revModelId != null &&
      revModelId.isNotEmpty) {
    final candidateCfg = settings.providerConfigs[revProviderKey];
    if (candidateCfg != null &&
        candidateCfg.enabled &&
        candidateCfg.isModelEnabled(revModelId)) {
      final sameAsMain =
          revProviderKey == mainProviderKey && revModelId == mainModelId;
      if (!sameAsMain) {
        resolvedReviewerConfig = candidateCfg;
        resolvedReviewerModelId = revModelId;
        resolvedReviewerWindow = await resolveContextWindow(
          revProviderKey,
          revModelId,
        );
      }
    } else {
      onReviewerUnavailable?.call(revProviderKey, revModelId);
    }
  }

  return AnswerReviewConfig(
    mode: mode,
    customReviewPrompt: settings.answerReviewPrompt,
    thinkingEnabled: settings.answerReviewThinkingEnabled,
    reviewThinkingBudget: settings.answerReviewThinkingBudgetFor(
      assistantThinkingBudget,
    ),
    reviewerConfig: resolvedReviewerConfig,
    reviewerModelId: resolvedReviewerModelId,
    reviewerContextWindowTokens: resolvedReviewerWindow,
    workspacePath: workspacePath,
    turnSignals: turnSignals,
  );
}

// ---------------------------------------------------------------------------
// Smart gate (§4.4)
// ---------------------------------------------------------------------------

/// Returns the skip reason (`'empty'`, `'dedup_subagent'`, `'dedup_skill'`,
/// `'gate'`, or `mode.value` when disabled) if the draft should NOT be
/// reviewed, or `null` when the draft should be reviewed.
String? answerReviewSkipReason({
  required AnswerReviewMode mode,
  required String draft,
  required int executedCallCount,
  bool auditSubagentCompleted = false,
  bool skillDisablesSelfReview = false,
}) {
  switch (mode) {
    case AnswerReviewMode.off:
      return mode.value;
    case AnswerReviewMode.always:
      return draft.trim().isNotEmpty ? null : 'empty';
    case AnswerReviewMode.smart:
      if (draft.trim().isEmpty) return 'empty';
      if (auditSubagentCompleted) return 'dedup_subagent';
      if (skillDisablesSelfReview) return 'dedup_skill';
      // Tool rounds produced evidence for the claims — review even a short
      // conclusion so tool results can't be silently mis-summarized (§4.4).
      if (executedCallCount > 0) return null;
      if (draft.length >= kAnswerReviewSmartLongAnswerChars) return null;
      if (draft.contains('```')) return null;
      if (draft.contains('http://') || draft.contains('https://')) return null;
      if (draft.length >= kAnswerReviewSmartNumberedAnswerChars) {
        if (draft.contains('%')) return null;
        if (RegExp(r'\d+').allMatches(draft).length >= 2) return null;
      }
      return 'gate';
  }
}

/// Whether the finished draft should be reviewed at all. `always` reviews
/// every non-empty draft; `smart` requires review-worthy evidence (tool
/// results, long answers, code, URLs, numbers/percentages) unless skipped by
/// Option 4B dedup; `off` never.
bool shouldReviewDraft({
  required AnswerReviewMode mode,
  required String draft,
  required int executedCallCount,
  bool auditSubagentCompleted = false,
  bool skillDisablesSelfReview = false,
}) =>
    answerReviewSkipReason(
      mode: mode,
      draft: draft,
      executedCallCount: executedCallCount,
      auditSubagentCompleted: auditSubagentCompleted,
      skillDisablesSelfReview: skillDisablesSelfReview,
    ) ==
    null;

// ---------------------------------------------------------------------------
// Review / revision turns (§6 / §10.1 buildReviewTurn / buildRevisionTurn)
// ---------------------------------------------------------------------------

/// Build the message list for the review call: a shallow copy of the run's
/// working messages with the review instruction merged into the trailing
/// user message (no consecutive-user shapes that some providers reject).
/// The final assistant draft is never part of [working] — it travels inside
/// the instruction's `<draft>` block.
List<Map<String, dynamic>> buildReviewTurn({
  required List<Map<String, dynamic>> working,
  required String draft,
  List<String> availableTools = const <String>[],
  String? customPrompt,
  bool preserveToolsOnWire = false,
}) => _appendInternalTurn(
  List<Map<String, dynamic>>.of(working),
  reviewInstruction(
    draft,
    availableTools: availableTools,
    customPrompt: customPrompt,
    preserveToolsOnWire: preserveToolsOnWire,
  ),
);

/// Build the message list for a **same-model** review call (Answer Review v2).
///
/// Uses multi-turn continuation (`[...working, assistant(draft), user(review)]`)
/// so the main run's prompt prefix stays cache-hot and the subsequent revision
/// turn can also reuse the cached `<draft>` tokens.
///
/// When [hasTrailingUserImages] is true and [working] ends with a `user`
/// message (no tool rounds ran), appending `assistant + user` would move that
/// user message off the tail and cause `ChatApiService` (which only attaches
/// `userImagePaths` on `isLast && role == 'user'`) to drop the images and break
/// the cache. In that case we fall back to merging into the trailing user turn.
List<Map<String, dynamic>> buildSameModelReviewMessages({
  required List<Map<String, dynamic>> working,
  required String draft,
  List<String> availableTools = const <String>[],
  String? customPrompt,
  bool preserveToolsOnWire = true,
  bool hasTrailingUserImages = false,
}) {
  if (hasTrailingUserImages &&
      working.isNotEmpty &&
      working.last['role'] == 'user') {
    return _appendInternalTurn(
      List<Map<String, dynamic>>.of(working),
      reviewInstruction(
        draft,
        availableTools: availableTools,
        customPrompt: customPrompt,
        preserveToolsOnWire: preserveToolsOnWire,
        draftInPriorAssistantTurn: false,
      ),
    );
  }
  return <Map<String, dynamic>>[
    ...working,
    <String, dynamic>{'role': 'assistant', 'content': draft},
    <String, dynamic>{
      'role': 'user',
      'content': reviewInstruction(
        draft,
        availableTools: availableTools,
        customPrompt: customPrompt,
        preserveToolsOnWire: preserveToolsOnWire,
        draftInPriorAssistantTurn: true,
      ),
    },
  ];
}

/// Build the message list for a **same-model** revision call (Answer Review v2).
///
/// Continues the exact [reviewMessages] conversation so the entire prefix
/// (`working + assistant(draft) + user(review)`) stays cached on the provider.
List<Map<String, dynamic>> buildSameModelRevisionMessages({
  required List<Map<String, dynamic>> reviewMessages,
  required String rawReviewVerdict,
  required String feedback,
  required List<Map<String, dynamic>> working,
  required String draft,
  bool hasTrailingUserImages = false,
}) {
  if (hasTrailingUserImages &&
      working.isNotEmpty &&
      working.last['role'] == 'user') {
    return buildRevisionTurn(
      working: working,
      draft: draft,
      issuesJson: feedback,
    );
  }
  final verdictTurnText = rawReviewVerdict.trim().isEmpty
      ? 'REVISE'
      : rawReviewVerdict;
  return <Map<String, dynamic>>[
    ...reviewMessages,
    <String, dynamic>{'role': 'assistant', 'content': verdictTurnText},
    <String, dynamic>{
      'role': 'user',
      'content': revisionContinuationInstruction(feedback),
    },
  ];
}

/// Build the message list for a **cross-model** review call (Answer Review v2).
///
/// Projects [working] through [buildSubagentParentContextBlock] (bounded
/// `<parent_conversation>` + `<tool_evidence>`) so foreign `tool_calls`,
/// `role:'tool'`, and provider-specific wire extras never reach an incompatible
/// reviewer provider (e.g. Anthropic HTTP 400 when `tools` is omitted).
List<Map<String, dynamic>> buildCrossModelReviewMessages({
  required List<Map<String, dynamic>> working,
  required String draft,
  List<String> availableTools = const <String>[],
  String? customPrompt,
  String? workspacePath,
  int? reviewerContextWindowTokens,
}) {
  final promptOverhead =
      estimateTextTokens(draft) +
      estimateTextTokens(customPrompt ?? kDefaultAnswerReviewPrompt) +
      800;
  final contextBlock = buildSubagentParentContextBlock(
    mode: SubagentContextMode.conversation,
    parentMessages: working,
    workspacePath: workspacePath,
    childContextWindowTokens: reviewerContextWindowTokens,
    existingChildPromptTokens: promptOverhead,
  );
  final instruction = reviewInstruction(
    draft,
    availableTools: availableTools,
    customPrompt: customPrompt,
    preserveToolsOnWire: false,
    draftInPriorAssistantTurn: false,
  );
  final content = contextBlock.trim().isEmpty
      ? instruction
      : '$contextBlock\n\n$instruction';
  return <Map<String, dynamic>>[
    <String, dynamic>{'role': 'user', 'content': content},
  ];
}

/// Build the message list for the main-model revision call after a cross-model
/// review returned REVISE.
List<Map<String, dynamic>> buildCrossModelRevisionMessages({
  required List<Map<String, dynamic>> working,
  required String draft,
  required String feedback,
  bool hasTrailingUserImages = false,
}) {
  if (hasTrailingUserImages &&
      working.isNotEmpty &&
      working.last['role'] == 'user') {
    return buildRevisionTurn(
      working: working,
      draft: draft,
      issuesJson: feedback,
    );
  }
  return <Map<String, dynamic>>[
    ...working,
    <String, dynamic>{'role': 'assistant', 'content': draft},
    <String, dynamic>{
      'role': 'user',
      'content': revisionContinuationInstruction(feedback),
    },
  ];
}

/// Extract the tool names the assistant actually had available. The reviewer
/// needs this list so it does not demand a tool that was never mounted (the
/// classic `illustrate`-not-attached case).
List<String> reviewToolNames(List<Map<String, dynamic>>? tools) {
  final names = <String>[];
  for (final tool in tools ?? const <Map<String, dynamic>>[]) {
    final fn = tool['function'];
    final name = fn is Map ? (fn['name'] ?? '').toString() : '';
    final fallback = (tool['name'] ?? '').toString();
    final resolved = name.isNotEmpty ? name : fallback;
    if (resolved.isNotEmpty && !names.contains(resolved)) names.add(resolved);
  }
  return names;
}

/// Build the message list for the revision call (same shaping rules).
List<Map<String, dynamic>> buildRevisionTurn({
  required List<Map<String, dynamic>> working,
  required String draft,
  required String issuesJson,
}) => _appendInternalTurn(
  List<Map<String, dynamic>>.of(working),
  revisionInstruction(draft, issuesJson),
);

List<Map<String, dynamic>> _appendInternalTurn(
  List<Map<String, dynamic>> messages,
  String instruction,
) {
  if (messages.isNotEmpty && messages.last['role'] == 'user') {
    // Merge into the trailing user message (copy first — the original map
    // belongs to the kernel's message list and must not be mutated).
    final last = messages.last;
    final merged = Map<String, dynamic>.of(last);
    merged['content'] = _mergeUserContent(last['content'], instruction);
    messages[messages.length - 1] = merged;
    return messages;
  }
  messages.add(<String, dynamic>{'role': 'user', 'content': instruction});
  return messages;
}

dynamic _mergeUserContent(dynamic content, String text) {
  if (content is String) {
    return content.isEmpty ? text : '$content\n\n$text';
  }
  if (content is List) {
    return <dynamic>[
      ...content,
      <String, dynamic>{'type': 'text', 'text': text},
    ];
  }
  return text;
}

// ---------------------------------------------------------------------------
// Prompts (§6, Appendix A / B)
// ---------------------------------------------------------------------------

String reviewInstruction(
  String draft, {
  List<String> availableTools = const <String>[],
  String? customPrompt,
  bool preserveToolsOnWire = false,
  bool draftInPriorAssistantTurn = false,
}) {
  final tools = availableTools.isEmpty
      ? 'No tools were available in this conversation.'
      : 'Tools available to the assistant: ${availableTools.join(', ')}.';
  final customTrimmed = customPrompt?.trim() ?? '';
  final isDefault =
      customTrimmed.isEmpty ||
      customTrimmed == kDefaultAnswerReviewPrompt.trim();
  final basePrompt = isDefault ? kDefaultAnswerReviewPrompt : customTrimmed;
  final noToolLine = preserveToolsOnWire
      ? '\nDo not call any tools in this review turn.'
      : '';

  if (basePrompt.contains('{{draft}}')) {
    var body = basePrompt
        .replaceAll('{{draft}}', draft)
        .replaceAll('{{tools}}', tools);
    if (!body.contains('[ANSWER REVIEW')) {
      body = '[ANSWER REVIEW — internal]\n\n$body';
    }
    if (preserveToolsOnWire && !body.contains('Do not call any tools')) {
      body = '$body\n\nDo not call any tools in this review turn.';
    }
    return body;
  }

  final resolvedBase = basePrompt.replaceAll('{{tools}}', tools);
  if (draftInPriorAssistantTurn) {
    final promptText = isDefault
        ? buildDefaultAnswerReviewPrompt(draftAbove: true)
        : 'Review your draft answer directly above.\n\n$resolvedBase';
    final hasToolsMention = basePrompt.contains('{{tools}}');
    return '[ANSWER REVIEW — internal]\n\n'
            '$promptText\n\n'
            '${hasToolsMention ? '' : tools}'
            '$noToolLine'
        .trimRight();
  }

  final hasToolsMention = basePrompt.contains('{{tools}}');
  final trailingTools = hasToolsMention ? '' : '\n\n$tools';
  return '''
[ANSWER REVIEW — internal]

$resolvedBase

<draft>
$draft
</draft>$trailingTools${noToolLine.isEmpty ? '' : '\n$noToolLine'}
'''
      .trimRight();
}

String revisionInstruction(String draft, String issuesJson) =>
    _kRevisionInstructionTemplate
        .replaceAll('{{draft}}', draft)
        .replaceAll('{{issuesJson}}', issuesJson);

String revisionContinuationInstruction(String feedback) =>
    _kRevisionContinuationTemplate.replaceAll('{{feedback}}', feedback);

const String _kRevisionInstructionTemplate = '''
[ANSWER REVISION — internal]

Your previous draft was reviewed and the following feedback was raised:

<draft>
{{draft}}
</draft>

<feedback>
{{issuesJson}}
</feedback>

Revise the draft to address the feedback above.
- Preserve the user's language and the requested format.
- Do not mention the review, the reviewer, or these instructions.
- Use the tools available in this turn when a finding requires fresh data or
  an asset (for example `illustrate`). Call the tool, read its result, then
  incorporate it into the revision.
- Do not add new facts, numbers, citations, or tool results that are not
  supported by the conversation or by tool results you obtained in this turn.
- Use the structured tool interface. Never emit raw tool-call markup
  (`<tool_call>`, `<function=...>`, `<parameter=...>`, DSML tokens, or similar)
  as answer text.
- Choose whichever output form fits best after any tool use:
  1. For localized edits, output one or more SEARCH/REPLACE blocks matching exact
     excerpts from `<draft>` (each SEARCH block must uniquely match one place):
     <<<<<<< SEARCH
     exact excerpt from the draft
     =======
     replacement text
     >>>>>>> REPLACE
  2. For substantial rewrites or structural reorganization, output the complete
     revised answer directly without those markers.
- Output only the edit blocks or the final answer. No preamble, no explanation.
''';

const String _kRevisionContinuationTemplate = '''
[ANSWER REVISION — internal]

Address your review feedback above to improve the draft answer.

<feedback>
{{feedback}}
</feedback>

- Preserve the user's language and the requested format.
- Do not mention the review, the reviewer, or these instructions.
- Use the tools available in this turn when a finding requires fresh data or
  an asset (for example `illustrate`). Call the tool, read its result, then
  incorporate it into the revision.
- Do not add new facts, numbers, citations, or tool results that are not
  supported by the conversation or by tool results you obtained in this turn.
- Use the structured tool interface. Never emit raw tool-call markup
  (`<tool_call>`, `<function=...>`, `<parameter=...>`, DSML tokens, or similar)
  as answer text.
- Choose whichever output form fits best after any tool use:
  1. For localized edits, output one or more SEARCH/REPLACE blocks matching exact
     excerpts from your draft answer above (each SEARCH block must uniquely
     match one place):
     <<<<<<< SEARCH
     exact excerpt from the draft
     =======
     replacement text
     >>>>>>> REPLACE
  2. For substantial rewrites or structural reorganization, output the complete
     revised answer directly without those markers.
- Output only the edit blocks or the final answer. No preamble, no explanation.
''';

// ---------------------------------------------------------------------------
// Hybrid Patch-First Revision Engine (Answer Review v2, Option R2)
// ---------------------------------------------------------------------------

/// Outcome of applying a revision response ([rawRevision]) to [draft].
class RevisionPatchResult {
  const RevisionPatchResult({
    required this.ok,
    required this.text,
    this.mode,
    this.appliedCount = 0,
    this.failReason,
  });

  final bool ok;
  final String text;

  /// `'patch'` | `'rewrite'` | null when empty.
  final String? mode;
  final int appliedCount;
  final String? failReason;
}

class _PatchBlock {
  const _PatchBlock(this.search, this.replace);
  final String search;
  final String replace;
}

final RegExp _kSearchMarkerLine = RegExp(r'^<{7}\s*SEARCH\s*$');
final RegExp _kSepMarkerLine = RegExp(r'^={7}\s*$');
final RegExp _kReplaceMarkerLine = RegExp(r'^>{7}\s*REPLACE\s*$');
final RegExp _kStandaloneFenceLine = RegExp(r'^```[a-zA-Z0-9_+-]*\s*$');
final RegExp _kClosingFenceLine = RegExp(r'^```\s*$');
final RegExp _kVariantSearchOrReplaceMarker = RegExp(
  r'^<{7}\s*SEARCH\b|^>{7}\s*REPLACE\b',
  caseSensitive: false,
);
final RegExp _kGenericConflictMarkerLine = RegExp(
  r'^(?:<{7}|>{7})(?:\s|$|[:(\[])',
);
final RegExp _kUnifiedDiffHunkHeader = RegExp(
  r'^@@ -\d+(?:,\d+)? \+\d+(?:,\d+)? @@',
);
final RegExp _kUnifiedDiffFileHeader = RegExp(
  r'^(?:---\s+\S|\+\+\+\s+\S|diff --git\s)',
);
final RegExp _kUnifiedDiffDeltaLine = RegExp(r'^[+-](?!--|\+\+)');

/// Strips one outer markdown fence only when the whole response is wrapped
/// in a single fenced block (no intermediate closing fence line).
String _stripSingleOuterFence(String raw) {
  final trimmed = raw.trim();
  if (!trimmed.startsWith('```')) return raw;
  final normalized = trimmed.replaceAll('\r\n', '\n');
  final lines = normalized.split('\n');
  if (lines.length < 3) return raw;
  if (!_kClosingFenceLine.hasMatch(lines.last.trim())) return raw;
  for (var i = 1; i < lines.length - 1; i++) {
    if (_kClosingFenceLine.hasMatch(lines[i].trim())) return raw;
  }
  return lines.sublist(1, lines.length - 1).join('\n');
}

/// Strip a single outer markdown fence only when the entire response is wrapped
/// in one fence containing `<<<<<<< SEARCH`. Notice per-block fences are also
/// tolerated directly by the `state == 0` loop.
String _unwrapPatchFenceIfWhole(String raw) {
  final inner = _stripSingleOuterFence(raw);
  if (identical(inner, raw) && inner == raw) return raw;
  if (!inner.contains('<<<<<<< SEARCH')) return raw;
  return inner;
}

bool _hasMalformedPatchMarkers(
  String candidate,
  List<String> lines,
  String draft, {
  required bool hasReplaceMarker,
}) {
  if (hasReplaceMarker) return true;
  if (lines.any((l) => _kVariantSearchOrReplaceMarker.hasMatch(l.trim()))) {
    return true;
  }

  final draftHasMarkers =
      draft.contains('<<<<<<<') && draft.contains('>>>>>>>');
  if (draftHasMarkers) return false;

  // Check top-level (non-fenced) conflict markers so fenced tutorials in a
  // full rewrite are preserved, while bare conflict blocks abort safely.
  var inFence = false;
  for (final line in lines) {
    final trimmed = line.trim();
    if (!inFence && _kStandaloneFenceLine.hasMatch(trimmed)) {
      inFence = true;
      continue;
    }
    if (inFence && _kClosingFenceLine.hasMatch(trimmed)) {
      inFence = false;
      continue;
    }
    if (!inFence && _kGenericConflictMarkerLine.hasMatch(trimmed)) {
      return true;
    }
  }

  // Also reject a whole-response single fenced block whose entire body uses
  // alternative conflict markers like <<<<<<< ORIGINAL ... >>>>>>> UPDATED.
  final unwrapped = _stripSingleOuterFence(candidate);
  if (unwrapped != candidate) {
    final innerLines = unwrapped.replaceAll('\r\n', '\n').split('\n');
    final hasOpen = innerLines.any(
      (l) =>
          _kGenericConflictMarkerLine.hasMatch(l.trim()) &&
          l.trim().startsWith('<'),
    );
    final hasClose = innerLines.any(
      (l) =>
          _kGenericConflictMarkerLine.hasMatch(l.trim()) &&
          l.trim().startsWith('>'),
    );
    if (hasOpen && hasClose) return true;
  }
  return false;
}

bool _looksLikeUnifiedDiffPatch(String candidate, String draft) {
  if (draft.contains('@@ -')) return false;
  final stripped = _stripSingleOuterFence(candidate);
  final lines = stripped.replaceAll('\r\n', '\n').split('\n');

  final topLevelLines = <String>[];
  var inFence = false;
  for (final line in lines) {
    final trimmed = line.trim();
    if (!inFence && _kStandaloneFenceLine.hasMatch(trimmed)) {
      inFence = true;
      continue;
    }
    if (inFence && _kClosingFenceLine.hasMatch(trimmed)) {
      inFence = false;
      continue;
    }
    if (!inFence) {
      topLevelLines.add(line);
    }
  }

  final hasHunk = topLevelLines.any(
    (l) => _kUnifiedDiffHunkHeader.hasMatch(l.trim()),
  );
  if (!hasHunk) return false;

  final hasHeaderOrDelta =
      topLevelLines.any((l) => _kUnifiedDiffFileHeader.hasMatch(l)) ||
      topLevelLines.any((l) => _kUnifiedDiffDeltaLine.hasMatch(l));
  return hasHeaderOrDelta;
}

/// Apply either localized `<<<<<<< SEARCH / ======= / >>>>>>> REPLACE` blocks
/// (via `edit_matchers.dart`, requiring a unique match of count == 1 per block)
/// or accept a full-text rewrite when no patch markers are present.
RevisionPatchResult applyRevisionOutput(String draft, String rawRevision) {
  if (rawRevision.trim().isEmpty) {
    return RevisionPatchResult(ok: false, text: draft, failReason: 'empty');
  }
  final candidate = _unwrapPatchFenceIfWhole(rawRevision);
  final normalized = candidate.replaceAll('\r\n', '\n');
  final lines = normalized.split('\n');

  final hasSearchMarker = lines.any(
    (l) => _kSearchMarkerLine.hasMatch(l.trim()),
  );
  final hasReplaceMarker = lines.any(
    (l) => _kReplaceMarkerLine.hasMatch(l.trim()),
  );

  if (!hasSearchMarker) {
    if (_hasMalformedPatchMarkers(
          candidate,
          lines,
          draft,
          hasReplaceMarker: hasReplaceMarker,
        ) ||
        _looksLikeUnifiedDiffPatch(candidate, draft)) {
      return RevisionPatchResult(
        ok: false,
        text: draft,
        mode: 'patch',
        failReason: 'revision_patch_failed',
      );
    }
    return RevisionPatchResult(ok: true, text: rawRevision, mode: 'rewrite');
  }

  // Parse strict SEARCH/REPLACE blocks.
  final blocks = <_PatchBlock>[];
  var state = 0; // 0 = outside, 1 = inSearch, 2 = inReplace
  final searchBuf = <String>[];
  final replaceBuf = <String>[];

  for (final line in lines) {
    final trimmedLine = line.trim();
    if (state == 0) {
      if (_kSearchMarkerLine.hasMatch(trimmedLine)) {
        state = 1;
        searchBuf.clear();
        replaceBuf.clear();
        continue;
      }
      if (_kStandaloneFenceLine.hasMatch(trimmedLine)) {
        continue;
      }
      if (_kSepMarkerLine.hasMatch(trimmedLine) ||
          _kReplaceMarkerLine.hasMatch(trimmedLine) ||
          trimmedLine.isNotEmpty) {
        return RevisionPatchResult(
          ok: false,
          text: draft,
          mode: 'patch',
          failReason: 'revision_patch_failed',
        );
      }
    } else if (state == 1) {
      if (_kSepMarkerLine.hasMatch(trimmedLine)) {
        state = 2;
        continue;
      }
      if (_kSearchMarkerLine.hasMatch(trimmedLine) ||
          _kReplaceMarkerLine.hasMatch(trimmedLine)) {
        return RevisionPatchResult(
          ok: false,
          text: draft,
          mode: 'patch',
          failReason: 'revision_patch_failed',
        );
      }
      searchBuf.add(line);
    } else {
      if (_kReplaceMarkerLine.hasMatch(trimmedLine)) {
        blocks.add(_PatchBlock(searchBuf.join('\n'), replaceBuf.join('\n')));
        state = 0;
        continue;
      }
      if (_kSearchMarkerLine.hasMatch(trimmedLine)) {
        return RevisionPatchResult(
          ok: false,
          text: draft,
          mode: 'patch',
          failReason: 'revision_patch_failed',
        );
      }
      replaceBuf.add(line);
    }
  }

  if (state != 0 || blocks.isEmpty) {
    return RevisionPatchResult(
      ok: false,
      text: draft,
      mode: 'patch',
      failReason: 'revision_patch_failed',
    );
  }

  var current = draft;
  for (final block in blocks) {
    if (block.search.trim().isEmpty) {
      return RevisionPatchResult(
        ok: false,
        text: draft,
        mode: 'patch',
        failReason: 'revision_patch_failed',
      );
    }
    final result = findEditMatches(current, block.search, block.replace);
    if (result.count != 1) {
      return RevisionPatchResult(
        ok: false,
        text: draft,
        mode: 'patch',
        failReason: 'revision_patch_failed',
      );
    }
    current = applyEditMatches(current, result.matches);
  }

  if (current.trim().isEmpty) {
    return RevisionPatchResult(
      ok: false,
      text: draft,
      mode: 'patch',
      failReason: 'revision_patch_failed',
    );
  }

  return RevisionPatchResult(
    ok: true,
    text: current,
    mode: 'patch',
    appliedCount: blocks.length,
  );
}

// ---------------------------------------------------------------------------
// Verdict model + tolerant parser (§7)
// ---------------------------------------------------------------------------

/// The parsed review verdict. JSON verdicts still honor the severity gate
/// (any blocker / major issue forces `revise`); plain-text PASS / REVISE is
/// accepted as the model's review answer without a rigid schema.
class ReviewVerdict {
  const ReviewVerdict({
    required this.verdict,
    required this.issues,
    this.parsed = false,
    this.rawFeedback = '',
  });

  final String verdict; // 'pass' | 'revise'
  final List<ReviewIssue> issues;

  /// `true` when the response yielded a recognized verdict (JSON or plain
  /// PASS / REVISE). An unrecognized response fail-opens to PASS with
  /// `parsed: false` — the driver then closes with `reviewed: false`.
  final bool parsed;

  /// Plain-text explanation when the verdict was not structured JSON.
  final String rawFeedback;

  bool get isRevise => verdict == 'revise';
  bool get hasBlockingIssues => issues.any((i) => i.isBlocking);

  /// Issues serialized for the revision prompt (blocker / major only —
  /// minor issues never trigger a rewrite).
  String blockingIssuesJson() {
    final blocking = issues.where((i) => i.isBlocking).toList();
    if (blocking.isEmpty) return '[]';
    try {
      return jsonEncode(<dynamic>[for (final i in blocking) i.toJson()]);
    } catch (_) {
      return '[]';
    }
  }

  /// Feedback payload passed into the revision prompt: plain-text feedback is
  /// passed verbatim rather than re-wrapped in synthetic JSON.
  String revisionFeedback() {
    if (rawFeedback.trim().isNotEmpty) return rawFeedback.trim();
    return blockingIssuesJson();
  }
}

/// Tolerant verdict parser (§7.2). Never throws: any failure degrades to a
/// `pass` verdict so the draft is preserved (fail-open).
ReviewVerdict parseReviewVerdict(String raw) {
  var text = raw.length > kAnswerReviewMaxRawChars
      ? raw.substring(0, kAnswerReviewMaxRawChars)
      : raw;

  // 1) strip markdown code fences, 2) trim.
  text = text.replaceAll(RegExp(r'```[a-zA-Z0-9_-]*'), '').trim();

  // 3) try the JSON object between the first '{' and the last '}'.
  final decoded = _tryDecodeJson(text);
  if (decoded != null) {
    final issues = _parseIssues(decoded['issues']);
    final rawVerdict = (decoded['verdict'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    final gated = issues.any((i) => i.isBlocking) ? 'revise' : 'pass';
    // An explicit, valid verdict is kept for the log only — the severity
    // gate owns the decision (§7.3).
    final normalized = (rawVerdict == 'pass' || rawVerdict == 'revise')
        ? rawVerdict
        : 'pass';
    developer.log(
      'answer_review.parse verdict=$normalized gated=$gated issues=${issues.length}',
      name: 'answer_review',
    );
    return ReviewVerdict(verdict: gated, issues: issues, parsed: true);
  }

  // 4) accept the simple review answer the prompt asks for: PASS, or REVISE
  //    followed by the explanation.
  //    Tier 1: first non-empty line opens with PASS / REVISE.
  //    Tier 2: explicit verdict line (e.g. `Verdict: PASS`, standalone `REVISE`,
  //            or last non-empty line opening with PASS / REVISE).
  //    Tier 3: guarded uppercase PASS / REVISE in prose (excluding negated cues
  //            such as `no REVISE needed` or `does not PASS`), else fail-open.
  final nonEmptyLines = text
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();
  final resolvedPlainVerdict = _resolvePlainTextVerdict(text, nonEmptyLines);
  if (resolvedPlainVerdict == 'revise') {
    final explanation = text
        .replaceFirst(
          RegExp(
            r'^(?:[\s>*_#`\-•]|verdict\s*:)*REVISE\b[:\s\-–—*_`]*',
            caseSensitive: false,
          ),
          '',
        )
        .trim();
    final feedback = explanation.isEmpty ? text : explanation;
    developer.log('answer_review.parse plain=revise', name: 'answer_review');
    return ReviewVerdict(
      verdict: 'revise',
      issues: <ReviewIssue>[
        ReviewIssue(
          severity: 'major',
          location: '',
          problem: feedback,
          fix: '',
        ),
      ],
      parsed: true,
      rawFeedback: feedback,
    );
  }
  if (resolvedPlainVerdict == 'pass') {
    developer.log('answer_review.parse plain=pass', name: 'answer_review');
    return ReviewVerdict(
      verdict: 'pass',
      issues: const <ReviewIssue>[],
      parsed: true,
    );
  }
  developer.log(
    'answer_review.parse_failed rawLength=${raw.length}',
    name: 'answer_review',
  );
  return ReviewVerdict(verdict: 'pass', issues: const <ReviewIssue>[]);
}

final RegExp _kLeadingVerdictNoise = RegExp(r'^[\s>*_#`\-•]+');
final RegExp _kVerdictPrefix = RegExp(r'^verdict\s*:\s*', caseSensitive: false);
final RegExp _kLeadingReviseToken = RegExp(r'^REVISE\b', caseSensitive: false);
final RegExp _kLeadingPassToken = RegExp(r'^PASS\b', caseSensitive: false);
final RegExp _kExplicitVerdictLabelLine = RegExp(
  r'^verdict\s*:\s*(PASS|REVISE)\b',
  caseSensitive: false,
);
final RegExp _kStandaloneVerdictLine = RegExp(
  r'^(PASS|REVISE)[.!?:;\s*_`—–-]*$',
  caseSensitive: false,
);
final RegExp _kUpperReviseWord = RegExp(r'\bREVISE\b');
final RegExp _kUpperPassWord = RegExp(r'\bPASS\b');
final RegExp _kReviseNegationBefore = RegExp(
  r"(?:\bno\b|\bnot\b|\bnever\b|\bnothing\s+to\b|\bno\s+need\s+to\b|\bneed\s+not\b|\bwithout\b|\bdon['’]t\b|\bdo\s+not\b|無須|無需|不需要|不用|不必)\s*$",
  caseSensitive: false,
);
final RegExp _kPassNegationBefore = RegExp(
  r"(?:\bno\b|\bnot\b|\bnever\b|\bcannot\b|\bcan['’]t\b|\bfailed\s+to\b|\bfails\s+to\b|\bdidn['’]t\b|\bdoes\s+not\b|\bdoesn['’]t\b|未|不|沒有)\s*$",
  caseSensitive: false,
);

String _cleanVerdictLine(String line) => line
    .replaceFirst(_kLeadingVerdictNoise, '')
    .replaceFirst(_kVerdictPrefix, '')
    .trim();

String? _leadingLineVerdict(String cleanedLine) {
  if (_kLeadingReviseToken.hasMatch(cleanedLine)) return 'revise';
  if (_kLeadingPassToken.hasMatch(cleanedLine)) return 'pass';
  return null;
}

bool _isNegatedMatch(String text, Match match, RegExp negationBefore) {
  final lineStart = text.lastIndexOf('\n', match.start);
  final prefix = text.substring(lineStart < 0 ? 0 : lineStart + 1, match.start);
  return negationBefore.hasMatch(prefix);
}

String? _resolvePlainTextVerdict(String text, List<String> nonEmptyLines) {
  if (nonEmptyLines.isEmpty) return null;

  // Tier 1: first non-empty line opening token.
  final firstVerdict = _leadingLineVerdict(
    _cleanVerdictLine(nonEmptyLines.first),
  );
  if (firstVerdict != null) return firstVerdict;

  // Tier 2: explicit verdict line anywhere (`Verdict: PASS` or standalone
  // `REVISE`), or last non-empty line opening with PASS / REVISE.
  String? explicitLineVerdict;
  for (final rawLine in nonEmptyLines) {
    final stripped = rawLine.replaceFirst(_kLeadingVerdictNoise, '').trim();
    final labelMatch = _kExplicitVerdictLabelLine.firstMatch(stripped);
    if (labelMatch != null) {
      explicitLineVerdict = labelMatch.group(1)!.toLowerCase();
      continue;
    }
    final standaloneMatch = _kStandaloneVerdictLine.firstMatch(stripped);
    if (standaloneMatch != null) {
      explicitLineVerdict = standaloneMatch.group(1)!.toLowerCase();
    }
  }
  if (explicitLineVerdict != null) return explicitLineVerdict;

  final lastVerdict = _leadingLineVerdict(
    _cleanVerdictLine(nonEmptyLines.last),
  );
  if (lastVerdict != null) return lastVerdict;

  // Tier 3: guarded uppercase prose fallback (skip negated mentions).
  Match? firstRevise;
  for (final m in _kUpperReviseWord.allMatches(text)) {
    if (!_isNegatedMatch(text, m, _kReviseNegationBefore)) {
      firstRevise = m;
      break;
    }
  }
  Match? firstPass;
  for (final m in _kUpperPassWord.allMatches(text)) {
    if (!_isNegatedMatch(text, m, _kPassNegationBefore)) {
      firstPass = m;
      break;
    }
  }
  if (firstRevise != null &&
      (firstPass == null || firstRevise.start < firstPass.start)) {
    return 'revise';
  }
  if (firstPass != null) return 'pass';
  return null;
}

Map<String, dynamic>? _tryDecodeJson(String text) {
  final start = text.indexOf('{');
  final end = text.lastIndexOf('}');
  if (start < 0 || end <= start) return null;
  try {
    final decoded = jsonDecode(text.substring(start, end + 1));
    if (decoded is Map<String, dynamic>) return decoded;
    if (decoded is Map) return decoded.cast<String, dynamic>();
  } catch (_) {
    // Fall through to the plain-text fallback.
  }
  return null;
}

List<ReviewIssue> _parseIssues(dynamic rawIssues) {
  if (rawIssues is! List) return const <ReviewIssue>[];
  final issues = <ReviewIssue>[];
  for (final entry in rawIssues) {
    if (issues.length >= kAnswerReviewMaxIssues) break;
    if (entry is! Map) continue;
    final severityRaw = (entry['severity'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    final severity = switch (severityRaw) {
      'blocker' => 'blocker',
      'major' => 'major',
      'minor' => 'minor',
      _ => 'major', // unknown severity parses conservative (§7.2)
    };
    issues.add(
      ReviewIssue(
        severity: severity,
        location: _clamp(
          (entry['location'] ?? ''),
          kAnswerReviewMaxLocationChars,
        ),
        problem: _clamp((entry['problem'] ?? ''), kAnswerReviewMaxProblemChars),
        fix: _clamp((entry['fix'] ?? ''), kAnswerReviewMaxFixChars),
      ),
    );
  }
  return issues;
}

String _clamp(dynamic value, int maxChars) {
  final text = value?.toString() ?? '';
  if (text.length <= maxChars) return text;
  return text.substring(0, maxChars);
}

// ---------------------------------------------------------------------------
// Body sanitizer (§5.2 invariant 3)
// ---------------------------------------------------------------------------

/// Strips keys in [kAnswerReviewStrippedExtraBodyKeys] from a custom extra
/// body so standalone non-parity requests stay text-only without overriding
/// model, messages, stream, or tool config.
Map<String, dynamic>? sanitizeReviewExtraBody(Map<String, dynamic>? body) {
  if (body == null || body.isEmpty) return body;
  final out = <String, dynamic>{};
  for (final entry in body.entries) {
    if (kAnswerReviewStrippedExtraBodyKeys.contains(entry.key)) continue;
    out[entry.key] = entry.value;
  }
  return out;
}
