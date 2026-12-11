// Pure-Dart trigger detection, filtering, and replacement logic for the
// composer `/` (Skills) and `@` (Subagents) autocomplete menus.
//
// Modeled after Anybuff's `Composer.tsx` mention detection & ordering, while
// honoring OmniChat's existing `/skill <name>` and leading `@<id>` contracts.
library;

import '../../../core/models/skill.dart';
import '../../../core/services/agent/subagent_profiles.dart';
import '../../../core/services/chat/conversation_mentions.dart';

enum ComposerAutocompleteKind { skill, subagent, conversation }

/// Active autocomplete trigger parsed from the text before the caret.
class ComposerAutocompleteTrigger {
  const ComposerAutocompleteTrigger({
    required this.kind,
    required this.start,
    required this.end,
    required this.query,
    required this.rawToken,
  });

  final ComposerAutocompleteKind kind;

  /// Inclusive start offset of the trigger token in the composer text.
  final int start;

  /// Exclusive end offset (equals caret offset).
  final int end;

  /// Lowercased query string used for filtering and match highlighting.
  final String query;

  /// Exact matched token text (`/`.. or `@`..), used as part of dismissal keys.
  final String rawToken;

  String get dismissalKey => '$start:$rawToken';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ComposerAutocompleteTrigger &&
          other.kind == kind &&
          other.start == start &&
          other.end == end &&
          other.query == query &&
          other.rawToken == rawToken;

  @override
  int get hashCode => Object.hash(kind, start, end, query, rawToken);
}

final RegExp _leadingSubagentPattern = RegExp(r'^(\s*)@([a-zA-Z0-9_-]*)$');

/// Anywhere in the text: `@conv:<query>`. The lookbehind keeps a token out of
/// word interiors (emails, code identifiers) while still accepting CJK
/// punctuation, which prose often runs straight into (`請參考，@conv:`).
final RegExp _conversationMentionPattern = RegExp(
  r'(?<![\w@])@conv:([^\n]*)$',
  caseSensitive: false,
);
final RegExp _slashSkillPrefixPattern = RegExp(
  r'(?:^|\s)(/skill[ \t]+([a-zA-Z0-9-]*))$',
  caseSensitive: false,
);
final RegExp _slashBarePattern = RegExp(r'(?:^|\s)(/([a-zA-Z0-9-]*))$');
final RegExp _whitespaceChar = RegExp(r'\s');

/// Returns true when the caret sits on a `/...` or `/skill ...` skill prompt
/// boundary (even if [hasSkills] is not yet known), so the caller can trigger a
/// background workspace skill refresh.
bool isSlashSkillPromptStart(String text, int caretOffset) {
  if (text.isEmpty || caretOffset <= 0 || caretOffset > text.length) {
    return false;
  }
  if (caretOffset < text.length &&
      !_whitespaceChar.hasMatch(text[caretOffset])) {
    return false;
  }
  final before = text.substring(0, caretOffset);
  return _slashSkillPrefixPattern.hasMatch(before) ||
      _slashBarePattern.hasMatch(before);
}

/// Returns true when [caretOffset] sits on a leading `@...` mention token
/// (optional leading whitespace only before the `@`), so the caller can
/// preload the conversation pool that backs the `@` menu's Conversations
/// entry. Mirrors the boundary rules of [detectComposerAutocomplete].
bool isAtSubagentPromptStart(String text, int caretOffset) {
  if (text.isEmpty || caretOffset <= 0 || caretOffset > text.length) {
    return false;
  }
  if (caretOffset < text.length &&
      !_whitespaceChar.hasMatch(text[caretOffset])) {
    return false;
  }
  return _leadingSubagentPattern.hasMatch(text.substring(0, caretOffset));
}

/// Detects an active `/` (Skill) or `@` (Subagent) autocomplete trigger at
/// [caretOffset].
///
/// Rules:
/// - Returns `null` when [caretOffset] is invalid or sits mid-word (next char
///   is non-whitespace).
/// - `@` triggers ONLY when [subagentsEnabled] is `true` and the `@` sits at
///   the beginning of the composer (optional leading whitespace, matching
///   `parseSubagentMention`). When [subagentsEnabled] is `false`, `@` is
///   completely suppressed.
/// - `/` triggers ONLY when [hasSkills] is `true` and sits at the start of
///   input or after whitespace; supports both `/<query>` and `/skill <query>`.
ComposerAutocompleteTrigger? detectComposerAutocomplete(
  String text,
  int caretOffset, {
  required bool subagentsEnabled,
  required bool hasSkills,
  List<ConversationMentionInfo> conversationMentions =
      const <ConversationMentionInfo>[],
}) {
  if (text.isEmpty || caretOffset <= 0 || caretOffset > text.length) {
    return null;
  }
  if (caretOffset < text.length &&
      !_whitespaceChar.hasMatch(text[caretOffset])) {
    return null;
  }

  final before = text.substring(0, caretOffset);

  // `@conv:` wins over the leading `@profile` form: the colon makes the two
  // unambiguous, and a finished reference must not re-open the menu.
  final conversationMatches = _conversationMentionPattern
      .allMatches(before)
      .toList(growable: false);
  if (conversationMatches.isNotEmpty) {
    final match = conversationMatches.last;
    final query = match.group(1) ?? '';
    if (!isCompleteConversationMention(query, conversationMentions)) {
      final start = match.start;
      return ComposerAutocompleteTrigger(
        kind: ComposerAutocompleteKind.conversation,
        start: start,
        end: caretOffset,
        query: query.trim().toLowerCase(),
        rawToken: before.substring(start),
      );
    }
  }

  if (subagentsEnabled) {
    final atMatch = _leadingSubagentPattern.firstMatch(before);
    if (atMatch != null) {
      final start = atMatch.group(1)!.length;
      return ComposerAutocompleteTrigger(
        kind: ComposerAutocompleteKind.subagent,
        start: start,
        end: caretOffset,
        query: (atMatch.group(2) ?? '').toLowerCase(),
        rawToken: before.substring(start),
      );
    }
  }

  if (hasSkills) {
    final skillMatch = _slashSkillPrefixPattern.firstMatch(before);
    if (skillMatch != null) {
      final rawToken = skillMatch.group(1)!;
      return ComposerAutocompleteTrigger(
        kind: ComposerAutocompleteKind.skill,
        start: caretOffset - rawToken.length,
        end: caretOffset,
        query: (skillMatch.group(2) ?? '').toLowerCase(),
        rawToken: rawToken,
      );
    }

    final slashMatch = _slashBarePattern.firstMatch(before);
    if (slashMatch != null) {
      final rawToken = slashMatch.group(1)!;
      return ComposerAutocompleteTrigger(
        kind: ComposerAutocompleteKind.skill,
        start: caretOffset - rawToken.length,
        end: caretOffset,
        query: (slashMatch.group(2) ?? '').toLowerCase(),
        rawToken: rawToken,
      );
    }
  }

  return null;
}

/// Filters and ranks [skills] by [query]:
/// 1. `name` starts with [query]
/// 2. `name` contains [query]
/// 3. `description` contains [query]
///
/// While typing a prefix of `'skill'` (`/s`..`/skill`) without a direct name/desc
/// match, returns all [skills] so manually typing `/skill ` does not flash empty.
List<SkillDefinition> filterAutocompleteSkills(
  List<SkillDefinition> skills,
  String query,
) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return List<SkillDefinition>.of(skills);

  final out = <SkillDefinition>[];
  final seen = <String>{};

  void addMatch(SkillDefinition s) {
    if (seen.add(s.name)) out.add(s);
  }

  for (final s in skills) {
    if (s.name.toLowerCase().startsWith(q)) addMatch(s);
  }
  for (final s in skills) {
    if (s.name.toLowerCase().contains(q)) addMatch(s);
  }
  for (final s in skills) {
    if (s.description.toLowerCase().contains(q)) addMatch(s);
  }

  if (out.isEmpty && 'skill'.startsWith(q)) {
    return List<SkillDefinition>.of(skills);
  }
  return out;
}

/// Filters and ranks [profiles] by [query]:
/// 1. `id` or `name` starts with [query]
/// 2. `id` or `name` contains [query]
/// 3. `description` contains [query]
List<SubagentProfile> filterAutocompleteSubagents(
  List<SubagentProfile> profiles,
  String query,
) {
  // Desktop-only profiles (`browser_use`) must never appear in the `@` menu
  // on Android/iOS (Phase 2 platform visibility).
  final visible = SubagentProfiles.visibleForPlatform(profiles);
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return List<SubagentProfile>.of(visible);

  final out = <SubagentProfile>[];
  final seen = <String>{};

  void addMatch(SubagentProfile p) {
    if (seen.add(p.id)) out.add(p);
  }

  for (final p in visible) {
    if (p.id.toLowerCase().startsWith(q) ||
        p.name.toLowerCase().startsWith(q)) {
      addMatch(p);
    }
  }
  for (final p in visible) {
    if (p.id.toLowerCase().contains(q) || p.name.toLowerCase().contains(q)) {
      addMatch(p);
    }
  }
  for (final p in visible) {
    if (p.description.toLowerCase().contains(q)) addMatch(p);
  }
  return out;
}

/// Filters and ranks conversations by title / assistant name / id, newest
/// first (the caller's pool order is preserved).
List<ConversationMentionInfo> filterAutocompleteConversations(
  List<ConversationMentionInfo> conversations,
  String query,
) => filterConversationMentions(conversations, query);

/// Replaces [trigger] inside [text] with [insertion], avoiding duplicate
/// trailing spaces when a space already follows [trigger.end].
({String text, int cursor}) applyAutocompleteSelection({
  required String text,
  required ComposerAutocompleteTrigger trigger,
  required String insertion,
}) {
  final after = text.substring(trigger.end);
  final hasTrailingSpace = insertion.endsWith(' ') && after.startsWith(' ');
  final effectiveInsertion = hasTrailingSpace
      ? insertion.substring(0, insertion.length - 1)
      : insertion;
  final nextText = text.replaceRange(
    trigger.start,
    trigger.end,
    effectiveInsertion,
  );
  final nextCursor =
      trigger.start + effectiveInsertion.length + (hasTrailingSpace ? 1 : 0);
  return (text: nextText, cursor: nextCursor);
}
