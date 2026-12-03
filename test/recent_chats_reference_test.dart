import 'package:flutter_test/flutter_test.dart';
import 'package:OmniChat/core/services/chat/recent_chats_reference.dart';

/// Builds a tag without embedding the literal `<think` sequence in source.
String _tag(String name, {bool closing = false}) =>
    '${String.fromCharCode(60)}${closing ? '/' : ''}$name>';

void main() {
  final thinkOpen = _tag('think');
  final thinkClose = _tag('think', closing: true);
  final thoughtOpen = _tag('thought');
  final thoughtClose = _tag('thought', closing: true);

  group('sanitizeReferenceContent', () {
    test('strips think and thought blocks', () {
      expect(
        sanitizeReferenceContent('Before ${thinkOpen}secret$thinkClose after'),
        'Before  after',
      );
      expect(
        sanitizeReferenceContent('${thoughtOpen}secret${thoughtClose}answer'),
        'answer',
      );
    });

    test('strips an unclosed thinking tail', () {
      expect(
        sanitizeReferenceContent('answer ${thinkOpen}streaming reasoning'),
        'answer',
      );
    });

    test('never leaks local attachment paths', () {
      final text = sanitizeReferenceContent(
        'see [image:C:\\Users\\me\\secret.png] and '
        '[file:C:\\Users\\me\\report.pdf|report.pdf|application/pdf]',
      );
      expect(text, isNot(contains('C:\\Users')));
      expect(text, contains('[image]'));
      expect(text, contains('[file: report.pdf]'));
    });

    test('drops a file marker without a name to an opaque tag', () {
      expect(sanitizeReferenceContent('[file:/tmp/x|]'), '[file]');
    });

    test('drops a malformed file marker that still carries a path', () {
      expect(
        sanitizeReferenceContent('see [file:C:\\Users\\me\\x.pdf]'),
        'see [file]',
      );
    });
  });

  group('buildReferenceSnippet', () {
    test('centres the query and collapses whitespace', () {
      final content =
          'line one\nline two\nwe decided to keep the queue design\nline four';
      final snippet = buildReferenceSnippet(
        content,
        'queue design',
        radius: 10,
      );
      expect(snippet, contains('queue design'));
      expect(snippet, isNot(contains('\n')));
      expect(snippet, startsWith('…'));
    });

    test('falls back to the head when the query is absent', () {
      final snippet = buildReferenceSnippet('abcdefghij', 'zzz', radius: 3);
      expect(snippet, 'abcdef…');
    });

    test('returns empty for empty content', () {
      expect(buildReferenceSnippet('   ', 'x'), '');
    });
  });

  group('buildDigestTranscript', () {
    test('includes both roles and the assistant conclusion', () {
      final text = buildDigestTranscript(const <ReferenceMessage>[
        ReferenceMessage(role: 'user', content: 'How should we refactor?'),
        ReferenceMessage(
          role: 'assistant',
          content: 'Move state to the controller. Done.',
        ),
      ]);
      expect(text, contains('User: How should we refactor?'));
      expect(text, contains('Assistant: Move state to the controller. Done.'));
    });

    test('takes the tail under budget and announces omitted messages', () {
      final messages = <ReferenceMessage>[
        for (var i = 0; i < 20; i++)
          ReferenceMessage(role: 'user', content: 'message $i ' * 20),
        ReferenceMessage(role: 'assistant', content: 'final conclusion'),
      ];
      final text = buildDigestTranscript(messages, budgetTokens: 40);
      expect(text, contains('final conclusion'));
      expect(text, contains('Older messages omitted'));
      expect(text, isNot(contains('message 0 ')));
    });

    test('truncates a single oversized message with a marker', () {
      final text = buildDigestTranscript(<ReferenceMessage>[
        ReferenceMessage(role: 'user', content: 'x' * 5000),
      ], budgetTokens: 100);
      expect(text, contains('[...truncated...]'));
      expect(text.length, lessThan(500));
    });

    test('returns empty when every message is empty after sanitising', () {
      expect(
        buildDigestTranscript(<ReferenceMessage>[
          ReferenceMessage(
            role: 'assistant',
            content: '${thinkOpen}only$thinkClose',
          ),
        ]),
        '',
      );
    });
  });
}
