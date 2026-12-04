import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/utils/citation_markers.dart';

void main() {
  const citations = <Map<String, dynamic>>[
    {
      'id': 'a1',
      'index': 1,
      'title': 'Alpha',
      'url': 'https://alpha.example/a',
    },
    {'id': 'b2', 'index': 2, 'title': 'Beta', 'url': 'https://beta.example/b'},
  ];

  group('resolveCitationMarkers', () {
    test('links a marker through its citation id', () {
      final out = resolveCitationMarkers('See [citation](1:a1).', citations);
      expect(out.text, 'See [1](<https://alpha.example/a>).');
      expect(out.sources.single.label, '1');
      expect(out.sources.single.title, 'Alpha');
      expect(out.sources.single.url, 'https://alpha.example/a');
    });

    test('falls back to the numeric index', () {
      final out = resolveCitationMarkers('[citation](2:2)', citations);
      expect(out.text, '[2](<https://beta.example/b>)');
      expect(out.sources.single.title, 'Beta');
    });

    test('falls back to a URL-like id', () {
      final out = resolveCitationMarkers(
        '[citation](1:example.com/page)',
        const <Map<String, dynamic>>[],
      );
      expect(out.text, '[1](<example.com/page>)');
      expect(out.sources.single.url, 'example.com/page');
    });

    test('degrades an unknown marker to a bare number', () {
      final out = resolveCitationMarkers('[citation](3:nope)', citations);
      expect(out.text, '[3]');
      expect(out.sources, isEmpty);
    });

    test('matches the label case-insensitively', () {
      final out = resolveCitationMarkers('[Citation](1:a1)', citations);
      expect(out.text, '[1](<https://alpha.example/a>)');
    });

    test('tolerates spaces around the label', () {
      final out = resolveCitationMarkers('[ citation ](1:a1)', citations);
      expect(out.text, '[1](<https://alpha.example/a>)');
      expect(hasCitationMarkers('[ citation ](1:a1)'), isTrue);
      expect(hasCitationMarkers('no markers here'), isFalse);
    });

    test('escapes brackets in titles and encodes link destinations', () {
      final out = resolveCitationMarkers('[citation](1:weird)', const [
        {
          'id': 'weird',
          'index': 1,
          'title': 'A [b] c',
          'url': 'https://x.example/a b<c>',
        },
      ]);
      expect(out.text, '[1](<https://x.example/a%20b%3Cc%3E>)');
      expect(
        formatCitationReferences(out.sources, header: '1 Citation'),
        '**1 Citation**\n\n[1] [A \\[b\\] c](<https://x.example/a%20b%3Cc%3E>)',
      );
    });

    test('leaves fenced code blocks untouched', () {
      const raw = '''```
[citation](1:a1)
```
[citation](1:a1)''';
      final out = resolveCitationMarkers(raw, citations);
      expect(out.text, '''```
[citation](1:a1)
```
[1](<https://alpha.example/a>)''');
    });

    test('leaves inline code spans untouched', () {
      final out = resolveCitationMarkers(
        '`[citation](1:a1)` [citation](1:a1)',
        citations,
      );
      expect(out.text, '`[citation](1:a1)` [1](<https://alpha.example/a>)');
    });

    test('keeps payloads that the renderer cannot parse', () {
      final out = resolveCitationMarkers('[citation](1:a:b)', citations);
      expect(out.text, '[citation](1:a:b)');
    });

    test('deduplicates sources in first-appearance order', () {
      final out = resolveCitationMarkers(
        '[citation](2:b2) then [citation](1:a1) then [citation](2:b2)',
        citations,
      );
      expect(out.sources.map((source) => source.label).toList(), ['2', '1']);
    });

    test('produces bare numbers in TXT mode', () {
      final out = resolveCitationMarkers(
        '[citation](1:a1)',
        citations,
        markdown: false,
      );
      expect(out.text, '[1]');
      expect(
        formatCitationReferences(
          out.sources,
          header: '1 Citation',
          markdown: false,
        ),
        '1 Citation\n\n[1] Alpha - https://alpha.example/a',
      );
    });
  });

  test('formatCitationReferences renders a Markdown source list', () {
    const sources = <CitationSource>[
      (label: '1', title: 'Alpha', url: 'https://alpha.example/a'),
    ];
    expect(
      formatCitationReferences(sources, header: '1 Citation'),
      '**1 Citation**\n\n[1] [Alpha](<https://alpha.example/a>)',
    );
    expect(formatCitationReferences(const [], header: '0 Citations'), '');
  });
}
