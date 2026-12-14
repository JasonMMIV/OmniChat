import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/models/skill.dart';
import 'package:OmniChat/core/services/agent/subagent_profiles.dart';
import 'package:OmniChat/features/home/utils/composer_autocomplete.dart';

SkillDefinition _skill(
  String name, {
  String description = '',
  SkillScope scope = SkillScope.global,
}) {
  return SkillDefinition(
    name: name,
    description: description,
    content: '# $name',
    filePath: '/skills/$name/SKILL.md',
    scope: scope,
  );
}

void main() {
  group('detectComposerAutocomplete - / skills', () {
    test('triggers on bare / at start, after space, and after newline', () {
      final atStart = detectComposerAutocomplete(
        '/',
        1,
        subagentsEnabled: true,
        hasSkills: true,
      );
      expect(atStart, isNotNull);
      expect(atStart!.kind, ComposerAutocompleteKind.skill);
      expect(atStart.start, 0);
      expect(atStart.end, 1);
      expect(atStart.query, '');

      final afterSpace = detectComposerAutocomplete(
        'please run /res',
        15,
        subagentsEnabled: true,
        hasSkills: true,
      );
      expect(afterSpace, isNotNull);
      expect(afterSpace!.kind, ComposerAutocompleteKind.skill);
      expect(afterSpace.start, 11);
      expect(afterSpace.end, 15);
      expect(afterSpace.query, 'res');

      final afterNewline = detectComposerAutocomplete(
        'hello\n/tw',
        9,
        subagentsEnabled: true,
        hasSkills: true,
      );
      expect(afterNewline, isNotNull);
      expect(afterNewline!.start, 6);
      expect(afterNewline.query, 'tw');
    });

    test('supports /skill <query> prefix', () {
      final blankAfterSkill = detectComposerAutocomplete(
        '/skill ',
        7,
        subagentsEnabled: true,
        hasSkills: true,
      );
      expect(blankAfterSkill, isNotNull);
      expect(blankAfterSkill!.kind, ComposerAutocompleteKind.skill);
      expect(blankAfterSkill.start, 0);
      expect(blankAfterSkill.end, 7);
      expect(blankAfterSkill.query, '');

      final withQuery = detectComposerAutocomplete(
        'use /skill deep-re',
        18,
        subagentsEnabled: true,
        hasSkills: true,
      );
      expect(withQuery, isNotNull);
      expect(withQuery!.start, 4);
      expect(withQuery.end, 18);
      expect(withQuery.query, 'deep-re');
    });

    test(
      'ignores mid-word slash, URLs, multi-slash paths, and empty skills',
      () {
        expect(
          detectComposerAutocomplete(
            'a/b',
            3,
            subagentsEnabled: true,
            hasSkills: true,
          ),
          isNull,
        );
        expect(
          detectComposerAutocomplete(
            'https://example.com',
            19,
            subagentsEnabled: true,
            hasSkills: true,
          ),
          isNull,
        );
        expect(
          detectComposerAutocomplete(
            '/usr/bin',
            8,
            subagentsEnabled: true,
            hasSkills: true,
          ),
          isNull,
        );
        expect(
          detectComposerAutocomplete(
            '/',
            1,
            subagentsEnabled: true,
            hasSkills: false,
          ),
          isNull,
        );
        expect(isSlashSkillPromptStart('/skill re', 9), isTrue);
      },
    );
  });

  group('detectComposerAutocomplete - @ subagents', () {
    test('triggers on leading @ with optional leading whitespace', () {
      final leading = detectComposerAutocomplete(
        '@',
        1,
        subagentsEnabled: true,
        hasSkills: false,
      );
      expect(leading, isNotNull);
      expect(leading!.kind, ComposerAutocompleteKind.subagent);
      expect(leading.start, 0);
      expect(leading.end, 1);
      expect(leading.query, '');

      final indented = detectComposerAutocomplete(
        '  @Rev',
        6,
        subagentsEnabled: true,
        hasSkills: false,
      );
      expect(indented, isNotNull);
      expect(indented!.start, 2);
      expect(indented.end, 6);
      expect(indented.query, 'rev');
    });

    test('does not trigger mid-sentence, on emails, or after space', () {
      expect(
        detectComposerAutocomplete(
          'test@example.com',
          16,
          subagentsEnabled: true,
          hasSkills: false,
        ),
        isNull,
      );
      expect(
        detectComposerAutocomplete(
          'hi @explore',
          11,
          subagentsEnabled: true,
          hasSkills: false,
        ),
        isNull,
      );
      expect(
        detectComposerAutocomplete(
          '@explore ',
          9,
          subagentsEnabled: true,
          hasSkills: false,
        ),
        isNull,
      );
    });

    test('suppresses @ completely when subagentsEnabled is false', () {
      expect(
        detectComposerAutocomplete(
          '@',
          1,
          subagentsEnabled: false,
          hasSkills: true,
        ),
        isNull,
      );
      expect(
        detectComposerAutocomplete(
          '@explore',
          8,
          subagentsEnabled: false,
          hasSkills: true,
        ),
        isNull,
      );
    });

    test('isAtSubagentPromptStart recognises the leading @ token', () {
      expect(isAtSubagentPromptStart('@', 1), isTrue);
      expect(isAtSubagentPromptStart('  @Rev', 6), isTrue);
      expect(isAtSubagentPromptStart('hi @explore', 11), isFalse);
      expect(isAtSubagentPromptStart('test@example.com', 16), isFalse);
      expect(isAtSubagentPromptStart('@explore ', 9), isFalse);
    });

    test('does not trigger when caret sits before non-whitespace char', () {
      expect(
        detectComposerAutocomplete(
          '@explore',
          2,
          subagentsEnabled: true,
          hasSkills: false,
        ),
        isNull,
      );
      expect(
        detectComposerAutocomplete(
          '/deep',
          2,
          subagentsEnabled: true,
          hasSkills: true,
        ),
        isNull,
      );
    });
  });

  group('filtering and replacement', () {
    test('filterAutocompleteSkills ranks prefix > substring > description and keeps list during /skill typing', () {
      final skills = [
        _skill('alpha', description: 'handles research work'),
        _skill('code-review', description: 'reviews diffs'),
        _skill('research-deep', description: 'deep dive'),
      ];

      final res = filterAutocompleteSkills(skills, 're');
      expect(res.map((s) => s.name), ['research-deep', 'code-review', 'alpha']);

      // Typing `/s`..`/skill` keeps all skills visible instead of flashing empty.
      expect(filterAutocompleteSkills(skills, 'sk').length, 3);
      expect(filterAutocompleteSkills(skills, 'skill').length, 3);
      expect(filterAutocompleteSkills(skills, 'nonexistent'), isEmpty);
    });

    test(
      'filterAutocompleteSubagents ranks prefix > substring > description',
      () {
        final profiles = [
          ...SubagentProfiles.builtIns,
          const SubagentProfile(
            id: 'qa_helper',
            name: 'QA Bot',
            description: 'Runs code audit',
          ),
        ];
        final res = filterAutocompleteSubagents(profiles, 're');
        expect(res.take(2).map((p) => p.id).toList(), [
          'reviewer',
          'researcher',
        ]);

        final exactRev = filterAutocompleteSubagents(profiles, 'rev');
        expect(exactRev.map((p) => p.id).toList(), ['reviewer']);
      },
    );

    test('applyAutocompleteSelection replaces token without duplicating trailing space', () {
      final trigger = detectComposerAutocomplete(
        '/de hello',
        3,
        subagentsEnabled: true,
        hasSkills: true,
      )!;
      final applied = applyAutocompleteSelection(
        text: '/de hello',
        trigger: trigger,
        insertion: '/skill deep-research ',
      );
      expect(applied.text, '/skill deep-research hello');
      expect(applied.cursor, '/skill deep-research '.length);
    });
  });
}
