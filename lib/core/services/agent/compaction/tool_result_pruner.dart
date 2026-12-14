// L0 tool-result middle pruner (IMPORT_PLAN_COWORK.md P1-2).
//
// Ported from deepseek-harness compaction-tool-result-pruner/config.ts:
// results over 8192 chars keep a 4096-char head and a 1024-char tail with a
// marker in the middle. Applied to replayed tool events and cross-turn
// `role:'tool'` messages at the `buildApiMessages` exit; the existing 32KB
// head/tail truncation in `chat_api_service` stays as the extreme-value
// backstop. Pure Dart, idempotent, non-destructive (mutates only the
// assembled projection, never Hive history).
library;

import 'dart:convert';

/// Results longer than this (chars) get middle-pruned.
const int toolResultPruneThresholdChars = 8192;

/// Chars kept from the head of a pruned result.
const int toolResultPruneHeadChars = 4096;

/// Chars kept from the tail of a pruned result.
const int toolResultPruneTailChars = 1024;

const String toolResultPruneMarker = '\n[... tool result middle pruned ...]\n';

bool _isHighSurrogate(int codeUnit) => codeUnit >= 0xD800 && codeUnit <= 0xDBFF;

bool _isLowSurrogate(int codeUnit) => codeUnit >= 0xDC00 && codeUnit <= 0xDFFF;

/// Surrogate-safe cut: never split a UTF-16 surrogate pair at [index].
int _safeCutIndex(String text, int index) {
  if (index <= 0) return 0;
  if (index >= text.length) return text.length;
  if (_isHighSurrogate(text.codeUnitAt(index - 1)) &&
      _isLowSurrogate(text.codeUnitAt(index))) {
    return index - 1;
  }
  return index;
}

String _middlePruneRaw(
  String text, {
  int headChars = toolResultPruneHeadChars,
  int tailChars = toolResultPruneTailChars,
}) {
  if (text.length <= headChars + tailChars + toolResultPruneMarker.length) {
    return text;
  }
  final headEnd = _safeCutIndex(text, headChars);
  final tailStart = _safeCutIndex(text, text.length - tailChars);
  if (tailStart <= headEnd) return text;
  return '${text.substring(0, headEnd)}$toolResultPruneMarker${text.substring(tailStart)}';
}

String? _tryPruneSubagentResultJson(String content) {
  if (!content.trimLeft().startsWith('{') ||
      !content.contains('"subagent_result"')) {
    return null;
  }
  Object? decoded;
  try {
    decoded = jsonDecode(content);
  } catch (_) {
    return null;
  }
  if (decoded is! Map || decoded['type'] != 'subagent_result') return null;

  final map = decoded.map((k, v) => MapEntry(k.toString(), v));

  void capAuxField(String key, int maxLen) {
    final val = map[key];
    if (val is! String || val.length <= maxLen) return;
    final headChars = (maxLen * 4) ~/ 5;
    final tailChars = maxLen - headChars;
    map[key] = _middlePruneRaw(val, headChars: headChars, tailChars: tailChars);
  }

  final rawSummary = map['summary'];
  if (rawSummary is! String) {
    capAuxField('error', 500);
    capAuxField('note', 300);
    try {
      final encoded = jsonEncode(map);
      return encoded.length <= toolResultPruneThresholdChars ? encoded : null;
    } catch (_) {
      return null;
    }
  }

  const openTag = '<subagent_summary>';
  const closeTag = '</subagent_summary>';
  var hasWrapper = false;
  var inner = rawSummary;
  if (rawSummary.startsWith(openTag) && rawSummary.endsWith(closeTag)) {
    hasWrapper = true;
    inner = rawSummary.substring(
      openTag.length,
      rawSummary.length - closeTag.length,
    );
    if (inner.startsWith('\n')) inner = inner.substring(1);
    if (inner.endsWith('\n')) inner = inner.substring(0, inner.length - 1);
  } else if (rawSummary.trimLeft().startsWith(openTag)) {
    hasWrapper = true;
    final trimmed = rawSummary.trimLeft();
    inner = trimmed.substring(openTag.length);
    if (inner.trimRight().endsWith(closeTag)) {
      final r = inner.trimRight();
      inner = r.substring(0, r.length - closeTag.length);
    }
    inner = inner.trim();
  }

  String wrap(String body) => hasWrapper ? '$openTag\n$body\n$closeTag' : body;

  String encodeWith(String body) {
    map['summary'] = wrap(body);
    return jsonEncode(map);
  }

  try {
    var headBudget = toolResultPruneHeadChars;
    var tailBudget = toolResultPruneTailChars;
    var encoded = encodeWith(
      _middlePruneRaw(inner, headChars: headBudget, tailChars: tailBudget),
    );
    if (encoded.length > toolResultPruneThresholdChars) {
      capAuxField('error', 500);
      capAuxField('note', 300);
      encoded = encodeWith(
        _middlePruneRaw(inner, headChars: headBudget, tailChars: tailBudget),
      );
    }
    var attempts = 0;
    while (encoded.length > toolResultPruneThresholdChars &&
        (headBudget + tailBudget) > 0 &&
        attempts < 32) {
      attempts++;
      headBudget = (headBudget * 3) ~/ 4;
      tailBudget = (tailBudget * 3) ~/ 4;
      final candidate = (headBudget + tailBudget) == 0
          ? toolResultPruneMarker.trim()
          : _middlePruneRaw(
              inner,
              headChars: headBudget,
              tailChars: tailBudget,
            );
      encoded = encodeWith(candidate);
    }
    return encoded.length <= toolResultPruneThresholdChars ? encoded : null;
  } catch (_) {
    return null;
  }
}

/// Returns the pruned text, or `null` when [content] is at or below the
/// threshold (also covers already-pruned results — the pruned form is
/// ~5.2k chars, well under the threshold, so re-pruning is a no-op).
String? pruneToolResultText(String content) {
  if (content.length <= toolResultPruneThresholdChars) return null;
  final jsonPruned = _tryPruneSubagentResultJson(content);
  if (jsonPruned != null) return jsonPruned;
  return _middlePruneRaw(content);
}

/// L0 pass over a neutral message list: middle-prune every `role:'tool'`
/// content string in place.
void applyToolResultMiddlePrune(List<Map<String, dynamic>> messages) {
  for (final m in messages) {
    if (m['role'] != 'tool') continue;
    final content = m['content'];
    if (content is! String) continue;
    final pruned = pruneToolResultText(content);
    if (pruned != null) m['content'] = pruned;
  }
}
