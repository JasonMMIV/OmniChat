// v1.31 (2026-12-10): tool-call argument codec regression tests.
//
// Locks the two properties the transports rely on:
//   * raw control characters inside JSON strings are repaired (the
//     multi-line-script failure mode), while structural whitespace of valid
//     pretty-printed JSON is never touched;
//   * an unrecoverable payload reports an error instead of silently becoming
//     an empty argument object.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/services/api/tool_arguments_codec.dart';

void main() {
  group('parseToolCallArguments', () {
    test('parses a plain object', () {
      final result = parseToolCallArguments(
        '{"pageId":1,"function":"() => document.title"}',
      );
      expect(result.error, isNull);
      expect(result.repaired, isFalse);
      expect(result.arguments['pageId'], 1);
      expect(result.arguments['function'], '() => document.title');
      expect(result.rawLength, greaterThan(0));
    });

    test('null, empty and whitespace-only payloads mean empty arguments', () {
      for (final raw in <Object?>[null, '', '   ', '\n\t']) {
        final result = parseToolCallArguments(raw);
        expect(result.error, isNull, reason: '$raw');
        expect(result.arguments, isEmpty, reason: '$raw');
      }
    });

    test('accepts an already-decoded map (Gemini sometimes returns one)', () {
      final result = parseToolCallArguments(<String, dynamic>{
        'pageId': 2,
        'function': '() => 1',
      });
      expect(result.error, isNull);
      expect(result.arguments['pageId'], 2);
    });

    test('rejects valid JSON that is not an object', () {
      final result = parseToolCallArguments('[1,2]');
      expect(result.error, isNotNull);
      expect(result.arguments, isEmpty);
    });

    test('repairs raw newlines inside a multi-line script string', () {
      // At runtime this contains REAL newlines inside the JSON string, which
      // JSON forbids. This is the AnyBuff browser-use failure shape.
      const raw = '{"pageId":1,"function":"() => {\n  return document.title;\n}"}';
      final result = parseToolCallArguments(raw);
      expect(result.error, isNull);
      expect(result.repaired, isTrue);
      expect(
        (result.arguments['function'] as String),
        contains('\n  return document.title;'),
      );
    });

    test('repairs raw tabs and control characters inside strings', () {
      final result = parseToolCallArguments('{"a\tb":"x\u0001y"}');
      expect(result.error, isNull);
      expect(result.repaired, isTrue);
      expect(result.arguments['a\tb'], 'x\u0001y');
    });

    test('never rewrites structural whitespace of valid pretty JSON', () {
      const pretty =
          '{\n  "pageId": 1,\n  "function": "() => document.title"\n}';
      final result = parseToolCallArguments(pretty);
      expect(result.error, isNull);
      expect(result.repaired, isFalse);
      expect(result.arguments['function'], '() => document.title');
    });

    test('preserves JSON escape sequences (no double escaping)', () {
      const escaped = '{"function":"() => {\\n  return 1;\\n}"}';
      final result = parseToolCallArguments(escaped);
      expect(result.error, isNull);
      expect(result.repaired, isFalse);
      expect(
        (result.arguments['function'] as String),
        contains('\n  return 1;'),
      );
      expect((result.arguments['function'] as String), isNot(contains(r'\n')));
    });

    test('an unrecoverable payload reports an error and empty arguments', () {
      final result = parseToolCallArguments('{"function": "() =>"');
      expect(result.error, isNotNull);
      expect(result.arguments, isEmpty);
      expect(result.rawLength, greaterThan(0));
    });
  });

  group('toolArgumentsErrorResult', () {
    test('is a structured tool_error the model can act on', () {
      final json =
          jsonDecode(
                toolArgumentsErrorResult(
                  toolName: 'chrome_devtools__evaluate_script',
                  detail: 'not valid JSON (42 chars)',
                ),
              )
              as Map<String, dynamic>;
      expect(json['type'], 'tool_error');
      expect(json['error'], 'invalid_tool_arguments');
      expect(json['tool'], 'chrome_devtools__evaluate_script');
      expect(json['message'].toString(), contains('NOT executed'));
      expect(json['message'].toString(), contains('42 chars'));
      expect(json['message'].toString(), contains('JSON object'));
    });
  });
}
