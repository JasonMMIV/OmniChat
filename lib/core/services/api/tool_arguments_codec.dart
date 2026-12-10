// v1.31 (2026-12-10): shared tool-call argument decoder.
//
// AnyBuff v3.42 hardened the analogous layer in its runtime: a schema
// validation layer must never rewrite a tool-call payload, because a silently
// emptied argument object reaches the MCP server as `{pageId}` and the server
// then reports a misleading schema error ("Specify exactly one of function or
// sourcePath"). OmniChat never strips undeclared keys, but the OpenAI /
// Responses / Claude / Gemini transports used to coerce every unparseable
// `arguments` string to `{}`.
//
// The decoder:
//   * parses a JSON object as-is;
//   * on failure, escapes RAW control characters that appear INSIDE string
//     literals (JSON forbids U+0000..U+001F there) and retries once. This is
//     the multi-line-script failure mode: a model serializes a script with
//     real newlines, the whole call would otherwise collapse to `{}`;
//   * leaves structural whitespace (pretty-printed JSON) byte-for-byte intact;
//   * reports the failure instead of hiding it, so the driver can fail loud.
library;

import 'dart:convert';

/// Outcome of decoding one model tool-call `arguments` value.
class ToolArgumentsParseResult {
  const ToolArgumentsParseResult({
    required this.arguments,
    this.error,
    this.repaired = false,
    this.rawLength = 0,
  });

  /// Decoded arguments. Empty when [error] is non-null.
  final Map<String, dynamic> arguments;

  /// Non-null when the call must NOT be executed as-is: the driver returns
  /// [toolArgumentsErrorResult] to the model instead of running the tool.
  final String? error;

  /// True when the control-character repair made an otherwise-invalid payload
  /// parseable. The decoded arguments are authoritative in that case.
  final bool repaired;

  /// Size of the raw payload, for diagnostics that must never log values.
  final int rawLength;
}

const ToolArgumentsParseResult _emptyArguments = ToolArgumentsParseResult(
  arguments: <String, dynamic>{},
);

/// Sentinel so a JSON `null` literal is not confused with a parse failure.
const Object _decodeFailure = Object();

/// Decode a tool-call `arguments` value.
///
/// Accepts an already-decoded map (Gemini sometimes returns one) or the raw
/// JSON string. Never throws: a payload that cannot be repaired is returned
/// as an empty map plus [ToolArgumentsParseResult.error].
ToolArgumentsParseResult parseToolCallArguments(Object? raw) {
  if (raw == null) return _emptyArguments;
  if (raw is Map) {
    final map = _asStringKeyedMap(raw);
    if (map == null) {
      return const ToolArgumentsParseResult(
        arguments: <String, dynamic>{},
        error: 'the arguments object has non-string keys',
      );
    }
    return ToolArgumentsParseResult(arguments: map);
  }

  final text = raw.toString();
  final rawLength = text.length;
  if (text.trim().isEmpty) return _emptyArguments;

  final direct = _tryDecode(text);
  if (!identical(direct, _decodeFailure)) {
    if (direct is Map) {
      final map = _asStringKeyedMap(direct);
      if (map == null) {
        return ToolArgumentsParseResult(
          arguments: const <String, dynamic>{},
          error: 'the arguments object has non-string keys',
          rawLength: rawLength,
        );
      }
      return ToolArgumentsParseResult(arguments: map, rawLength: rawLength);
    }
    return ToolArgumentsParseResult(
      arguments: const <String, dynamic>{},
      error: 'expected a JSON object, got ${direct.runtimeType}',
      rawLength: rawLength,
    );
  }

  final repairedText = escapeRawControlCharactersInJsonStrings(text);
  if (repairedText != text) {
    final repaired = _tryDecode(repairedText);
    if (!identical(repaired, _decodeFailure) && repaired is Map) {
      final map = _asStringKeyedMap(repaired);
      if (map != null) {
        return ToolArgumentsParseResult(
          arguments: map,
          repaired: true,
          rawLength: rawLength,
        );
      }
    }
  }

  return ToolArgumentsParseResult(
    arguments: const <String, dynamic>{},
    error: 'not valid JSON ($rawLength chars)',
    rawLength: rawLength,
  );
}

/// Escape raw control characters that appear inside JSON string literals.
///
/// Structural whitespace between tokens (the newlines of pretty-printed JSON)
/// is outside strings and is preserved exactly. Backslash escapes are never
/// rewritten, so `\\n` stays a JSON escape and cannot become `\\\\n`.
String escapeRawControlCharactersInJsonStrings(String input) {
  final out = StringBuffer();
  var inString = false;
  var escaped = false;
  for (var i = 0; i < input.length; i++) {
    final unit = input.codeUnitAt(i);
    if (!inString) {
      if (unit == 0x22) inString = true; // opening quote
      out.writeCharCode(unit);
      continue;
    }
    if (escaped) {
      escaped = false;
      out.writeCharCode(unit);
      continue;
    }
    if (unit == 0x5C) {
      escaped = true; // backslash starts a JSON escape sequence
      out.writeCharCode(unit);
      continue;
    }
    if (unit == 0x22) {
      inString = false; // closing quote
      out.writeCharCode(unit);
      continue;
    }
    if (unit >= 0x20) {
      out.writeCharCode(unit);
      continue;
    }
    String? replacement;
    if (unit == 0x08) {
      replacement = r'\b';
    } else if (unit == 0x09) {
      replacement = r'\t';
    } else if (unit == 0x0A) {
      replacement = r'\n';
    } else if (unit == 0x0C) {
      replacement = r'\f';
    } else if (unit == 0x0D) {
      replacement = r'\r';
    }
    if (replacement != null) {
      out.write(replacement);
    } else {
      out.write(r'\u00');
      out.write(unit.toRadixString(16).padLeft(2, '0'));
    }
  }
  return out.toString();
}

/// Structured result for a tool call whose arguments could not be decoded.
///
/// Used by `AgentOrchestrator` and `SubagentRunner` in place of executing the
/// tool with an empty argument map. `detail` carries the codec's length-based
/// message only; the payload itself is never included.
String toolArgumentsErrorResult({
  required String toolName,
  required String detail,
}) => jsonEncode(<String, dynamic>{
  'type': 'tool_error',
  'error': 'invalid_tool_arguments',
  'message':
      'Tool "$toolName" was NOT executed because its arguments could not be '
      'decoded ($detail). Re-issue the same call once with compact, valid '
      'JSON: escape double quotes and newlines INSIDE string values, and '
      'pass the arguments as a JSON object rather than a string.',
  'tool': toolName,
});

Map<String, dynamic>? _asStringKeyedMap(Map raw) {
  final out = <String, dynamic>{};
  for (final entry in raw.entries) {
    if (entry.key is! String) return null;
    out[entry.key as String] = entry.value;
  }
  return out;
}

Object? _tryDecode(String text) {
  try {
    return jsonDecode(text);
  } on FormatException {
    return _decodeFailure;
  }
}
