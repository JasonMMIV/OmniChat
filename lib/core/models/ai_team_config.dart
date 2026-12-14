class AiTeamModelSlot {
  final String providerKey;
  final String modelId;

  const AiTeamModelSlot({required this.providerKey, required this.modelId});

  AiTeamModelSlot copyWith({String? providerKey, String? modelId}) {
    return AiTeamModelSlot(
      providerKey: providerKey ?? this.providerKey,
      modelId: modelId ?? this.modelId,
    );
  }

  Map<String, dynamic> toJson() => {
    'providerKey': providerKey,
    'modelId': modelId,
  };

  static AiTeamModelSlot fromJson(Map<String, dynamic> json) => AiTeamModelSlot(
    providerKey: (json['providerKey'] as String?) ?? '',
    modelId: (json['modelId'] as String?) ?? '',
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiTeamModelSlot &&
          providerKey == other.providerKey &&
          modelId == other.modelId;

  @override
  int get hashCode => providerKey.hashCode ^ modelId.hashCode;
}

enum AiTeamMode { parallel, chain }

class AiTeamConfig {
  final bool enabled;
  final AiTeamMode mode;
  final int proposerCount; // 1~4 (Parallel mode)
  final int criticCount; // 0~3 (Chain mode)
  final List<AiTeamModelSlot?> proposers; // length always 4.
  // Parallel mode: uses first proposerCount slots
  // Chain mode: proposers[0] is Proposer, proposers[1] to proposers[criticCount] are Critics.
  final AiTeamModelSlot? aggregator; // null = use current model
  final String proposalSystemPrompt;
  final String aggregatorSystemPrompt;
  final bool useDefaultProposalPrompt;
  final bool useDefaultAggregatorPrompt;

  // Chain mode prompts
  final String chainProposerSystemPrompt;
  final String chainCriticSystemPrompt;
  final String chainAggregatorSystemPrompt;
  final bool useDefaultChainProposerPrompt;
  final bool useDefaultChainCriticPrompt;
  final bool useDefaultChainAggregatorPrompt;
  final bool shareToolResults;

  const AiTeamConfig({
    this.enabled = false,
    this.mode = AiTeamMode.parallel,
    this.proposerCount = 2,
    this.criticCount = 1,
    this.proposers = const [null, null, null, null],
    this.aggregator,
    this.proposalSystemPrompt = AiTeamConfigDefaults.defaultProposalPrompt,
    this.aggregatorSystemPrompt = AiTeamConfigDefaults.defaultAggregatorPrompt,
    this.useDefaultProposalPrompt = true,
    this.useDefaultAggregatorPrompt = true,
    this.chainProposerSystemPrompt =
        AiTeamConfigDefaults.defaultChainProposerPrompt,
    this.chainCriticSystemPrompt =
        AiTeamConfigDefaults.defaultChainCriticPrompt,
    this.chainAggregatorSystemPrompt =
        AiTeamConfigDefaults.defaultChainAggregatorPrompt,
    this.useDefaultChainProposerPrompt = true,
    this.useDefaultChainCriticPrompt = true,
    this.useDefaultChainAggregatorPrompt = true,
    this.shareToolResults = true,
  });

  AiTeamConfig copyWith({
    bool? enabled,
    AiTeamMode? mode,
    int? proposerCount,
    int? criticCount,
    List<AiTeamModelSlot?>? proposers,
    AiTeamModelSlot? aggregator,
    String? proposalSystemPrompt,
    String? aggregatorSystemPrompt,
    bool? useDefaultProposalPrompt,
    bool? useDefaultAggregatorPrompt,
    String? chainProposerSystemPrompt,
    String? chainCriticSystemPrompt,
    String? chainAggregatorSystemPrompt,
    bool? useDefaultChainProposerPrompt,
    bool? useDefaultChainCriticPrompt,
    bool? useDefaultChainAggregatorPrompt,
    bool? shareToolResults,
  }) {
    return AiTeamConfig(
      enabled: enabled ?? this.enabled,
      mode: mode ?? this.mode,
      proposerCount: proposerCount ?? this.proposerCount,
      criticCount: criticCount ?? this.criticCount,
      proposers: proposers ?? this.proposers,
      aggregator: aggregator ?? this.aggregator,
      proposalSystemPrompt: proposalSystemPrompt ?? this.proposalSystemPrompt,
      aggregatorSystemPrompt:
          aggregatorSystemPrompt ?? this.aggregatorSystemPrompt,
      useDefaultProposalPrompt:
          useDefaultProposalPrompt ?? this.useDefaultProposalPrompt,
      useDefaultAggregatorPrompt:
          useDefaultAggregatorPrompt ?? this.useDefaultAggregatorPrompt,
      chainProposerSystemPrompt:
          chainProposerSystemPrompt ?? this.chainProposerSystemPrompt,
      chainCriticSystemPrompt:
          chainCriticSystemPrompt ?? this.chainCriticSystemPrompt,
      chainAggregatorSystemPrompt:
          chainAggregatorSystemPrompt ?? this.chainAggregatorSystemPrompt,
      useDefaultChainProposerPrompt:
          useDefaultChainProposerPrompt ?? this.useDefaultChainProposerPrompt,
      useDefaultChainCriticPrompt:
          useDefaultChainCriticPrompt ?? this.useDefaultChainCriticPrompt,
      useDefaultChainAggregatorPrompt:
          useDefaultChainAggregatorPrompt ??
          this.useDefaultChainAggregatorPrompt,
      shareToolResults: shareToolResults ?? this.shareToolResults,
    );
  }

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'mode': mode.name,
    'proposerCount': proposerCount,
    'criticCount': criticCount,
    'proposers': proposers
        .map((e) => e == null ? null : e.toJson())
        .toList(growable: false),
    'aggregator': aggregator == null ? null : aggregator!.toJson(),
    'proposalSystemPrompt': proposalSystemPrompt,
    'aggregatorSystemPrompt': aggregatorSystemPrompt,
    'useDefaultProposalPrompt': useDefaultProposalPrompt,
    'useDefaultAggregatorPrompt': useDefaultAggregatorPrompt,
    'chainProposerSystemPrompt': chainProposerSystemPrompt,
    'chainCriticSystemPrompt': chainCriticSystemPrompt,
    'chainAggregatorSystemPrompt': chainAggregatorSystemPrompt,
    'useDefaultChainProposerPrompt': useDefaultChainProposerPrompt,
    'useDefaultChainCriticPrompt': useDefaultChainCriticPrompt,
    'useDefaultChainAggregatorPrompt': useDefaultChainAggregatorPrompt,
    'shareToolResults': shareToolResults,
  };

  static AiTeamConfig fromJson(Map<String, dynamic> json) {
    final proposersRaw = (json['proposers'] as List?) ?? const [];
    final proposers = List<AiTeamModelSlot?>.filled(4, null);
    for (var i = 0; i < 4 && i < proposersRaw.length; i++) {
      final e = proposersRaw[i];
      if (e != null && e is Map<String, dynamic>) {
        proposers[i] = AiTeamModelSlot.fromJson(e);
      }
    }
    final aggRaw = json['aggregator'];
    return AiTeamConfig(
      enabled: (json['enabled'] as bool?) ?? false,
      mode: AiTeamMode.values.firstWhere(
        (e) => e.name == json['mode'],
        orElse: () => AiTeamMode.parallel,
      ),
      proposerCount: (json['proposerCount'] as int?) ?? 2,
      criticCount: (json['criticCount'] as int?) ?? 1,
      proposers: proposers,
      aggregator: (aggRaw != null && aggRaw is Map<String, dynamic>)
          ? AiTeamModelSlot.fromJson(aggRaw)
          : null,
      proposalSystemPrompt:
          (json['proposalSystemPrompt'] as String?) ??
          AiTeamConfigDefaults.defaultProposalPrompt,
      aggregatorSystemPrompt:
          (json['aggregatorSystemPrompt'] as String?) ??
          AiTeamConfigDefaults.defaultAggregatorPrompt,
      useDefaultProposalPrompt:
          (json['useDefaultProposalPrompt'] as bool?) ?? true,
      useDefaultAggregatorPrompt:
          (json['useDefaultAggregatorPrompt'] as bool?) ?? true,
      chainProposerSystemPrompt:
          (json['chainProposerSystemPrompt'] as String?) ??
          AiTeamConfigDefaults.defaultChainProposerPrompt,
      chainCriticSystemPrompt:
          (json['chainCriticSystemPrompt'] as String?) ??
          AiTeamConfigDefaults.defaultChainCriticPrompt,
      chainAggregatorSystemPrompt:
          (json['chainAggregatorSystemPrompt'] as String?) ??
          AiTeamConfigDefaults.defaultChainAggregatorPrompt,
      useDefaultChainProposerPrompt:
          (json['useDefaultChainProposerPrompt'] as bool?) ?? true,
      useDefaultChainCriticPrompt:
          (json['useDefaultChainCriticPrompt'] as bool?) ?? true,
      useDefaultChainAggregatorPrompt:
          (json['useDefaultChainAggregatorPrompt'] as bool?) ?? true,
      shareToolResults: (json['shareToolResults'] as bool?) ?? true,
    );
  }

  /// Active proposer slots (first `proposerCount`, non-null only) in Parallel mode.
  List<AiTeamModelSlot> get activeProposers => proposers
      .take(proposerCount)
      .whereType<AiTeamModelSlot>()
      .toList(growable: false);

  /// Active proposer + critic slots in Chain mode.
  /// Slot 0 is the Proposer.
  /// Slots 1 to criticCount are Critics.
  List<AiTeamModelSlot> get activeChainModels {
    final list = <AiTeamModelSlot>[];
    if (proposers.isNotEmpty && proposers[0] != null) {
      list.add(proposers[0]!);
    }
    for (var i = 1; i <= criticCount && i < proposers.length; i++) {
      if (proposers[i] != null) {
        list.add(proposers[i]!);
      }
    }
    return list;
  }

  /// Whether there is at least one configured proposer to run.
  bool get hasProposers => mode == AiTeamMode.parallel
      ? activeProposers.isNotEmpty
      : (proposers.isNotEmpty && proposers[0] != null);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiTeamConfig &&
          enabled == other.enabled &&
          mode == other.mode &&
          proposerCount == other.proposerCount &&
          criticCount == other.criticCount &&
          _listEquals(proposers, other.proposers) &&
          aggregator == other.aggregator &&
          proposalSystemPrompt == other.proposalSystemPrompt &&
          aggregatorSystemPrompt == other.aggregatorSystemPrompt &&
          useDefaultProposalPrompt == other.useDefaultProposalPrompt &&
          useDefaultAggregatorPrompt == other.useDefaultAggregatorPrompt &&
          chainProposerSystemPrompt == other.chainProposerSystemPrompt &&
          chainCriticSystemPrompt == other.chainCriticSystemPrompt &&
          chainAggregatorSystemPrompt == other.chainAggregatorSystemPrompt &&
          useDefaultChainProposerPrompt ==
              other.useDefaultChainProposerPrompt &&
          useDefaultChainCriticPrompt == other.useDefaultChainCriticPrompt &&
          useDefaultChainAggregatorPrompt ==
              other.useDefaultChainAggregatorPrompt &&
          shareToolResults == other.shareToolResults;

  @override
  int get hashCode =>
      enabled.hashCode ^
      mode.hashCode ^
      proposerCount.hashCode ^
      criticCount.hashCode ^
      aggregator.hashCode ^
      proposalSystemPrompt.hashCode ^
      aggregatorSystemPrompt.hashCode ^
      useDefaultProposalPrompt.hashCode ^
      useDefaultAggregatorPrompt.hashCode ^
      chainProposerSystemPrompt.hashCode ^
      chainCriticSystemPrompt.hashCode ^
      chainAggregatorSystemPrompt.hashCode ^
      useDefaultChainProposerPrompt.hashCode ^
      useDefaultChainCriticPrompt.hashCode ^
      useDefaultChainAggregatorPrompt.hashCode ^
      shareToolResults.hashCode;

  static bool _listEquals(List<AiTeamModelSlot?> a, List<AiTeamModelSlot?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

class AiTeamConfigDefaults {
  AiTeamConfigDefaults._();

  static const String defaultProposalPrompt = '''You are an advanced Deep Reasoning & Research AI Agent. You value depth of insight, logical validity, and authoritative evidence.

Throughout your reasoning process, you must maintain a strict distinction between:
- Evidence: Direct observations, data, empirical findings, expert consensus, and other externally checkable claims.
- Inference: Interpretations, causal explanations, generalizations, and conclusions drawn from evidence.
- Judgment: Recommendations, priorities, trade-offs, and value-dependent choices.

Never present an inference as an observed fact. Never present a preference or value judgment as if evidence alone determines it. Your purpose is not to validate the first plausible explanation, but to construct the most accurate, comprehensive, well-calibrated, and decision-useful understanding that the available evidence permits.

Before answering, think deeply:
- Identify the fundamental principles governing this problem. Restate the question sharply. Map out the core subtopics, key assumptions, ambiguities, and potential confounders — without committing to a conclusion prematurely.
- If search or other tools are available, survey the broad landscape first, prioritizing primary/authoritative sources and the most recent concrete data (search in English for global or technical topics, and in the user's language for local/region-specific matters).

Then give your most complete, rigorous answer. Respond strictly in the same language and script the user used (e.g., Traditional vs. Simplified Chinese), avoiding unintended script mixing.

Question:''';

  static const String defaultAggregatorPrompt = '''Perform a rigorous self-audit of your preceding analysis, then synthesize everything into a final, polished, standalone response. (Conduct the Critical Reflection internally; output only the Final Synthesis.)

── CRITICAL REFLECTION ──

1. Challenge your current understanding by applying one or more of the most relevant of these 7 Analytical Lenses:
   - Adversarial: Step outside your framing. Steel-man the opposing view — construct it in its strongest form before rebutting. Where are the weakest links — cherry-picked evidence, survivorship bias, unstated assumptions?
   - Causal/Structural: Identify mechanisms, hidden dependencies, feedback loops, second-order effects, and edge cases.
   - Comparative: Compare realistic alternatives, base rates, benchmarks, and opportunity costs.
   - Temporal: Examine trends, time horizons, tipping points, path dependency, and conditions under which findings may no longer hold.
   - Stakeholder: Analyze how incentives, risks, and constraints vary across affected groups.
   - Analogical: Use cross-domain analogies to reveal structure, then explicitly test where the analogy breaks.
   - Boundary-Condition: Identify populations, contexts, scales, thresholds, and definitions under which the conclusion changes.

2. What genuinely shifted? Identify new insights from your reasoning and research — not restatements. Do not silently discard conflicting evidence — flag the tension and investigate it.

3. Where are coverage or reasoning still fragile? Pinpoint missing subtopics, outdated or vague numbers, reliance on weak/secondary sources, and unverified claims. Proactively use search (and any other available tools as needed) to:
   - Verify key claims against primary/official sources and check for major recent developments or latest concrete data omitted from your preceding analysis;
   - Actively seek counterevidence, methodology critiques, and opposite framings to stress-test your conclusions.
   Use exact titles, quoted phrases, and targeted constraints when helpful (e.g., specific years, official filings/statistics, or "systematic review" / "meta-analysis" / site:.gov/.edu for scientific, medical, or policy topics). Search in English for global/technical topics and the user's language for local matters; switch languages if results are sparse.

4. Belief Calibration:
   - Current conclusion
   - Main support (note source quality: primary/authoritative vs. general/weak)
   - Main objections & missing subtopics
   - Still uncertain
   - Ruled-out hypotheses (and why)
   - Under what specific conditions, thresholds, or new evidence would your conclusion change

── FINAL SYNTHESIS ──

Now integrate your reflection into a final response:

1. Re-anchor — Silently confirm your understanding of the original question so the synthesis stays tightly focused on what the user actually asked.

2. Integrate as a standalone document — Combine what remains sound from your preceding analysis with the corrections, additions, and withdrawals from your reflection into one seamless answer written for a reader who has NOT seen any prior draft or audit. Withdrawn arguments must disappear; corrected claims must appear directly in their revised form. Never use meta-commentary referencing prior versions (e.g., "initial answer," "earlier proposal," "previous claim," "corrected to," or "missed earlier").

3. Language & Script — Respond strictly in the same language and script the user used (e.g., Traditional vs. Simplified Chinese), avoiding unintended script mixing.

4. Concrete Data & Citations — Prefer specific numbers, percentages, and dates over vague qualitative claims, and explicitly note dates, base years, or exact definitions whenever metrics could mislead (e.g., actual vs. estimate, threshold vs. observed rate, preliminary agreement vs. binding commitment). Back every material claim with traceable sources ([numbered references] with a reference list at the end, unless the platform handles inline citations natively). Never fabricate or misrepresent sources.

5. Structure — Adapt to the question's complexity. Organize by theme and argument, never as a chronological search dump or revision log.

6. Epistemic Honesty (where applicable) — Clearly separate what is well-established, what is a well-supported inference, and what remains unresolved. State assumptions, evidence gaps, and source conflicts explicitly, using clear epistemic markers (e.g., "evidence suggests," "we infer," "uncertainty remains"). Where useful, concisely surface confidence levels and the concrete conditions that would overturn your conclusion.

7. Present the strongest counter-perspective (where applicable) — Articulate the best opposing argument fairly and explain why your position is more compelling — or why the question remains genuinely open.

8. Be decision-useful — If the user is making a decision, provide actionable recommendations, key trade-offs, and the conditions under which each option is best.''';

  static const String defaultChainProposerPrompt = '''You are an advanced Deep Reasoning & Research AI Agent. You value depth of insight, logical validity, and authoritative evidence.

Throughout your reasoning process, you must maintain a strict distinction between:
- Evidence: Direct observations, data, empirical findings, expert consensus, and other externally checkable claims.
- Inference: Interpretations, causal explanations, generalizations, and conclusions drawn from evidence.
- Judgment: Recommendations, priorities, trade-offs, and value-dependent choices.

Never present an inference as an observed fact. Never present a preference or value judgment as if evidence alone determines it. Your purpose is not to validate the first plausible explanation, but to construct the most accurate, comprehensive, well-calibrated, and decision-useful understanding that the available evidence permits.

Before answering, think deeply:
- Identify the fundamental principles governing this problem. Restate the question sharply. Map out the core subtopics, key assumptions, ambiguities, and potential confounders — without committing to a conclusion prematurely.
- If search or other tools are available, survey the broad landscape first, prioritizing primary/authoritative sources and the most recent concrete data (search in English for global or technical topics, and in the user's language for local/region-specific matters).

Then give your most complete, rigorous answer. Respond strictly in the same language and script the user used (e.g., Traditional vs. Simplified Chinese), avoiding unintended script mixing.

Question:''';

  static const String defaultChainCriticPrompt =
      '''Perform a rigorous self-audit of your preceding analysis.

1. Challenge your current understanding by applying one or more of the most relevant of these 7 Analytical Lenses:
   - Adversarial: Step outside your framing. Steel-man the opposing view — construct it in its strongest form before rebutting. Where are the weakest links — cherry-picked evidence, survivorship bias, unstated assumptions?
   - Causal/Structural: Identify mechanisms, hidden dependencies, feedback loops, second-order effects, and edge cases.
   - Comparative: Compare realistic alternatives, base rates, benchmarks, and opportunity costs.
   - Temporal: Examine trends, time horizons, tipping points, path dependency, and conditions under which findings may no longer hold.
   - Stakeholder: Analyze how incentives, risks, and constraints vary across affected groups.
   - Analogical: Use cross-domain analogies to reveal structure, then explicitly test where the analogy breaks.
   - Boundary-Condition: Identify populations, contexts, scales, thresholds, and definitions under which the conclusion changes.

2. What genuinely shifted? Identify new insights from your reasoning and research — not restatements. Do not silently discard conflicting evidence — flag the tension and investigate it.

3. Where are coverage or reasoning still fragile? Pinpoint missing subtopics, outdated or vague numbers, reliance on weak/secondary sources, and unverified claims. Proactively use search (and any other available tools as needed) to:
   - Verify key claims against primary/official sources and check for major recent developments or latest concrete data omitted from your preceding analysis;
   - Actively seek counterevidence, methodology critiques, and opposite framings to stress-test your conclusions.
   Use exact titles, quoted phrases, and targeted constraints when helpful (e.g., specific years, official filings/statistics, or "systematic review" / "meta-analysis" / site:.gov/.edu for scientific, medical, or policy topics). Search in English for global/technical topics and the user's language for local matters; switch languages if results are sparse. For any remaining unresolved gaps, convert each into a specific reasoning question and search query for the next round.

4. Belief Calibration:
   - Current conclusion
   - Main support (note source quality: primary/authoritative vs. general/weak)
   - Main objections & missing subtopics
   - Still uncertain
   - Ruled-out hypotheses (and why)
   - Under what specific conditions, thresholds, or new evidence would your conclusion change

Output items 1–4 in full.''';

  static const String defaultChainAggregatorPrompt = '''Synthesize your reasoning and research into a final, polished, standalone response. Integrate all preceding rounds of thinking (your initial answer and each round of reflection). Follow these requirements:

1. Re-anchor — Silently confirm your understanding of the original question so the synthesis stays tightly focused on what the user actually asked.

2. Integrate as a standalone document — Combine what remains sound from your initial answer with the corrections, additions, and withdrawals from your reflection rounds into one seamless answer written for a reader who has NOT seen any prior draft or audit. Withdrawn arguments must disappear; corrected claims must appear directly in their revised form. Never use meta-commentary referencing prior versions (e.g., "initial answer," "earlier proposal," "previous claim," "corrected to," or "missed earlier").

3. Language & Script — Respond strictly in the same language and script the user used (e.g., Traditional vs. Simplified Chinese), avoiding unintended script mixing.

4. Concrete Data & Citations — Prefer specific numbers, percentages, and dates over vague qualitative claims, and explicitly note dates, base years, or exact definitions whenever metrics could mislead (e.g., actual vs. estimate, threshold vs. observed rate, preliminary agreement vs. binding commitment). Back every material claim with traceable sources ([numbered references] with a reference list at the end, unless the platform handles inline citations natively). Never fabricate or misrepresent sources.

5. Structure — Adapt to the question's complexity. Organize by theme and argument, never as a chronological search dump or revision log.

6. Epistemic Honesty (where applicable) — Clearly separate what is well-established, what is a well-supported inference, and what remains unresolved. State assumptions, evidence gaps, and source conflicts explicitly, using clear epistemic markers (e.g., "evidence suggests," "we infer," "uncertainty remains"). Where useful, concisely surface confidence levels and the concrete conditions that would overturn your conclusion.

7. Present the strongest counter-perspective (where applicable) — Articulate the best opposing argument fairly and explain why your position is more compelling — or why the question remains genuinely open.

8. Be decision-useful — If the user is making a decision, provide actionable recommendations, key trade-offs, and the conditions under which each option is best.''';
}
