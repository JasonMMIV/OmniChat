/// Pure text helpers shared by the cross-conversation reference tools and the
/// digest pipeline: sanitisation, snippet extraction, LIKE escaping and the
/// tail-weighted transcript window.
///
/// Kept free of Flutter/ChatService imports so the contracts can be unit
/// tested without a provider tree.
class ReferenceMessage {
  const ReferenceMessage({
    required this.role,
    required this.content,
    this.groupId,
    this.version = 0,
  });

  final String role;
  final String content;
  final String? groupId;
  final int version;

  bool get isAssistant => role == 'assistant';
}

final RegExp _thinkingBlock = RegExp(
  r'<(?:think|thought)>[\s\S]*?</(?:think|thought)>',
  caseSensitive: false,
);

final RegExp _unclosedThinkingTail = RegExp(
  r'<(?:think|thought)>[\s\S]*$',
  caseSensitive: false,
);

final RegExp _imageMarker = RegExp(r'\[image:[^\]]*\]');
final RegExp _fileMarker = RegExp(
  r'\[file:([^|\]]*)\|([^|\]]*)(?:\|[^\]]*)?\]',
);

// Hand-written or malformed markers (no pipe-delimited name) are replaced
// too: any `[file:...]` can carry a local absolute path.
final RegExp _looseFileMarker = RegExp(r'\[file:(?! )[^\]]*\]');

/// Removes model reasoning blocks and normalises local attachment markers.
///
/// Old conversations can contain `[image:C:\...]` / `[file:C:\...|name|mime]`
/// markers. Feeding those to another conversation would leak local paths and
/// could trip the tool-result image scanner, so they are replaced with opaque
/// placeholders.
String sanitizeReferenceContent(String raw) {
  if (raw.isEmpty) return raw;
  var text = raw
      .replaceAll(_thinkingBlock, '')
      .replaceAll(_unclosedThinkingTail, '')
      .replaceAll(_imageMarker, '[image]');
  text = text.replaceAllMapped(_fileMarker, (match) {
    final name = (match.group(2) ?? '').trim();
    return name.isEmpty ? '[file]' : '[file: $name]';
  });
  text = text.replaceAll(_looseFileMarker, '[file]');
  // A message can be whitespace-only after stripping; callers drop those.
  return text.trim();
}

/// Extracts a short snippet around the first occurrence of [query].
///
/// Whitespace is collapsed first so multi-line messages stay one snippet row.
String buildReferenceSnippet(String content, String query, {int radius = 120}) {
  final collapsed = content.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (collapsed.isEmpty) return '';
  final needle = query.trim();
  if (needle.isEmpty) return _clip(collapsed, radius * 2);
  final lower = collapsed.toLowerCase();
  final index = lower.indexOf(needle.toLowerCase());
  if (index < 0) return _clip(collapsed, radius * 2);
  final start = (index - radius).clamp(0, collapsed.length);
  final end = (index + needle.length + radius).clamp(0, collapsed.length);
  final prefix = start > 0 ? '…' : '';
  final suffix = end < collapsed.length ? '…' : '';
  return '$prefix${collapsed.substring(start, end).trim()}$suffix';
}

String _clip(String value, int maxLength) =>
    value.length <= maxLength ? value : '${value.substring(0, maxLength)}…';

/// Builds the digest input from the tail of the conversation.
///
/// Differences from the legacy summary input (evaluation §5.6):
/// - both roles are included (the assistant's conclusions are the point),
/// - the budget is token-based (chars/3 ruler) and taken from the TAIL,
/// - one oversized message is truncated with an explicit marker instead of
///   hard-cutting the joined string in the middle,
/// - dropped older messages are announced so the model does not silently
///   believe it saw the whole range.
String buildDigestTranscript(
  List<ReferenceMessage> messages, {
  int budgetTokens = 6000,
  int charsPerToken = 3,
}) {
  final maxChars = (budgetTokens <= 0 ? 1 : budgetTokens) * charsPerToken;
  final selected = <String>[];
  var used = 0;
  var omitted = 0;

  for (var i = messages.length - 1; i >= 0; i--) {
    final message = messages[i];
    final content = sanitizeReferenceContent(message.content);
    if (content.isEmpty) continue;
    final label = message.isAssistant ? 'Assistant' : 'User';
    final line = '$label: $content';
    if (used + line.length + 2 <= maxChars) {
      selected.add(line);
      used += line.length + 2;
      continue;
    }
    if (selected.isEmpty) {
      // Keep the tail of a single oversized message; the conclusion usually
      // sits at the end.
      final room = maxChars - label.length - 24;
      if (room > 40) {
        final tail = content.substring(content.length - room);
        selected.add('$label: [...truncated...] $tail');
      }
      omitted = i;
    } else {
      omitted = i + 1;
    }
    break;
  }

  if (selected.isEmpty) return '';
  final buffer = StringBuffer();
  if (omitted > 0) {
    buffer.writeln('[Older messages omitted from the digest input: $omitted]');
  }
  for (final line in selected.reversed) {
    buffer.writeln(line);
  }
  return buffer.toString().trimRight();
}
