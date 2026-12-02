import 'dart:convert';

import '../../../models/chat_message.dart';

/// Renders the compressed range as text for the fallback (non-cache-friendly)
/// compression layers. Levels mirror the OpenCode degradation ladder:
///
/// * 0 — full text + full tool arguments/results
/// * 1 — tool results head/tail 2000 chars
/// * 2 — tool results removed, arguments 2000 chars
/// * 3 — user text only, each message 2000 chars
/// * 4 — level 3 plus drop-oldest exchanges until the char budget fits
String renderCompressionSource(
  List<ChatMessage> messages, {
  required int level,
  required int maxChars,
  required List<Map<String, dynamic>> Function(String messageId) readEvents,
}) {
  if (messages.isEmpty) return '(no messages)';
  final boundedMax = maxChars <= 0 ? 2000 : maxChars;
  switch (level.clamp(0, 4)) {
    case 0:
      return _render(
        messages,
        readEvents,
        resultHeadTail: 0,
        includeToolResults: true,
        includeArguments: true,
        userOnly: false,
        dropOldest: false,
      );
    case 1:
      return _render(
        messages,
        readEvents,
        resultHeadTail: 2000,
        includeToolResults: true,
        includeArguments: true,
        userOnly: false,
        dropOldest: false,
      );
    case 2:
      return _render(
        messages,
        readEvents,
        resultHeadTail: 0,
        includeToolResults: false,
        includeArguments: true,
        userOnly: false,
        dropOldest: false,
      );
    case 3:
      return _render(
        messages,
        readEvents,
        resultHeadTail: 0,
        includeToolResults: false,
        includeArguments: false,
        userOnly: true,
        dropOldest: false,
      );
    default:
      return _render(
        messages,
        readEvents,
        resultHeadTail: 0,
        includeToolResults: false,
        includeArguments: false,
        userOnly: true,
        dropOldest: true,
        maxChars: boundedMax,
      );
  }
}

String _render(
  List<ChatMessage> messages,
  List<Map<String, dynamic>> Function(String messageId) readEvents, {
  required int resultHeadTail,
  required bool includeToolResults,
  required bool includeArguments,
  required bool userOnly,
  required bool dropOldest,
  int maxChars = 0,
}) {
  final turns = _splitTurns(messages);
  final renderedTurns = <String>[];
  if (dropOldest) {
    var omitted = 0;
    final budget = maxChars <= 0 ? 12000 : maxChars;
    var total = 0;
    for (var i = turns.length - 1; i >= 0; i--) {
      final text = _renderTurn(
        turns[i],
        readEvents,
        resultHeadTail: resultHeadTail,
        includeToolResults: includeToolResults,
        includeArguments: includeArguments,
        userOnly: userOnly,
      );
      if (text.trim().isEmpty) continue;
      if (total + text.length > budget && renderedTurns.isNotEmpty) {
        omitted = i + 1;
        break;
      }
      renderedTurns.insert(0, text);
      total += text.length;
    }
    if (omitted > 0) {
      renderedTurns.insert(0, '[$omitted older exchanges omitted]');
    }
    return renderedTurns.join('\n\n');
  }
  for (final turn in turns) {
    final text = _renderTurn(
      turn,
      readEvents,
      resultHeadTail: resultHeadTail,
      includeToolResults: includeToolResults,
      includeArguments: includeArguments,
      userOnly: userOnly,
    );
    if (text.trim().isNotEmpty) renderedTurns.add(text);
  }
  return renderedTurns.join('\n\n');
}

List<List<ChatMessage>> _splitTurns(List<ChatMessage> messages) {
  final turns = <List<ChatMessage>>[];
  for (final message in messages) {
    if (message.role == 'user' || turns.isEmpty) {
      turns.add(<ChatMessage>[message]);
    } else {
      turns.last.add(message);
    }
  }
  return turns;
}

String _renderTurn(
  List<ChatMessage> turn,
  List<Map<String, dynamic>> Function(String messageId) readEvents, {
  required int resultHeadTail,
  required bool includeToolResults,
  required bool includeArguments,
  required bool userOnly,
}) {
  final buffer = StringBuffer();
  for (final message in turn) {
    if (userOnly && message.role != 'user') continue;
    final body = message.content.trim();
    if (body.isNotEmpty) {
      buffer.writeln(
        '${message.role == 'assistant' ? 'Assistant' : 'User'}: '
        '${_bounded(body, userOnly ? 2000 : 0)}',
      );
    }
    if (message.role != 'assistant') continue;
    final events = readEvents(message.id);
    if (events.isEmpty) continue;
    for (final event in events) {
      final name = (event['name'] ?? '').toString().trim();
      if (name.isEmpty) continue;
      final status = (event['status'] ?? event['approvalState'] ?? '')
          .toString();
      buffer.writeln('  [tool] $name${status.isEmpty ? '' : ' ($status)'}');
      if (includeArguments) {
        final args = _encode(event['arguments']);
        if (args.isNotEmpty) {
          buffer.writeln(
            '    arguments: ${_bounded(args, includeToolResults ? 0 : 2000)}',
          );
        }
      }
      if (includeToolResults) {
        final result = (event['content'] ?? '').toString();
        if (result.isNotEmpty) {
          buffer.writeln('    result: ${_bounded(result, resultHeadTail)}');
        }
      }
    }
  }
  return buffer.toString().trimRight();
}

String _encode(Object? value) {
  if (value == null) return '';
  if (value is String) return value;
  try {
    return jsonEncode(value);
  } catch (_) {
    return value.toString();
  }
}

String _bounded(String text, int headTail) {
  if (headTail <= 0 || text.length <= headTail * 2 + 64) return text;
  return '${text.substring(0, headTail)}\n'
      '...[${text.length - headTail * 2} chars omitted]...\n'
      '${text.substring(text.length - headTail)}';
}
