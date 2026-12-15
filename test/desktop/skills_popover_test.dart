import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/models/skill.dart';
import 'package:OmniChat/desktop/skills_popover.dart';
import 'package:OmniChat/l10n/app_localizations.dart';

SkillDefinition _skill(
  String name, {
  String description = 'Description',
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

Widget _host({
  required GlobalKey anchorKey,
  required double anchorWidth,
  required List<SkillDefinition> skills,
  required ValueChanged<SkillDefinition?> onResult,
}) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: Stack(
        children: [
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Builder(
                builder: (context) {
                  return SizedBox(
                    key: anchorKey,
                    width: anchorWidth,
                    height: 96,
                    child: ElevatedButton(
                      onPressed: () async {
                        final result = await showDesktopSkillsPopover(
                          context,
                          anchorKey: anchorKey,
                          skills: skills,
                        );
                        onResult(result);
                      },
                      child: const Text('open-skills'),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

void main() {
  testWidgets(
    'desktop Skills popover aligns 1:1 with 836px capsule, floats 8px above, and uses 4-sided 14px radius',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final anchorKey = GlobalKey();
      SkillDefinition? result;
      final skills = [
        _skill(
          'deep-research',
          description: 'Multi-angle research',
          scope: SkillScope.project,
        ),
        _skill('tw-translator', description: 'Traditional Chinese translation'),
      ];

      await tester.pumpWidget(
        _host(
          anchorKey: anchorKey,
          anchorWidth: 836,
          skills: skills,
          onResult: (value) => result = value,
        ),
      );

      await tester.tap(find.text('open-skills'));
      await tester.pumpAndSettle();

      final popoverFinder = find.byKey(
        const ValueKey('desktop-skills-popover'),
      );
      expect(popoverFinder, findsOneWidget);

      final anchorRect = tester.getRect(find.byKey(anchorKey));
      final popoverRect = tester.getRect(popoverFinder);

      expect(popoverRect.width, closeTo(836.0, 0.1));
      expect(popoverRect.left, closeTo(anchorRect.left, 0.1));
      expect(popoverRect.right, closeTo(anchorRect.right, 0.1));
      expect(anchorRect.top - popoverRect.bottom, closeTo(8.0, 0.1));

      final clip = tester.widget<ClipRRect>(
        find
            .descendant(of: popoverFinder, matching: find.byType(ClipRRect))
            .first,
      );
      expect(clip.borderRadius, const BorderRadius.all(Radius.circular(14)));

      final shadowBox = tester.widget<DecoratedBox>(
        find
            .descendant(of: popoverFinder, matching: find.byType(DecoratedBox))
            .first,
      );
      final decoration = shadowBox.decoration as BoxDecoration;
      expect(decoration.boxShadow, isNotNull);
      expect(decoration.boxShadow!.single.offset, Offset.zero);
      expect(decoration.boxShadow!.single.blurStyle, BlurStyle.outer);

      // Tapping a skill returns it and closes the overlay.
      await tester.tap(find.text('deep-research'));
      await tester.pumpAndSettle();

      expect(result?.name, 'deep-research');
      expect(popoverFinder, findsNothing);
    },
  );

  testWidgets(
    'tapping outside desktop Skills popover closes and returns null',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final anchorKey = GlobalKey();
      SkillDefinition? result = _skill('sentinel');

      await tester.pumpWidget(
        _host(
          anchorKey: anchorKey,
          anchorWidth: 836,
          skills: [_skill('alpha')],
          onResult: (value) => result = value,
        ),
      );

      await tester.tap(find.text('open-skills'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('desktop-skills-popover')),
        findsOneWidget,
      );

      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      expect(result, isNull);
      expect(
        find.byKey(const ValueKey('desktop-skills-popover')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'narrower viewport aligns 1:1 with 476px anchor without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(500, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final anchorKey = GlobalKey();

      await tester.pumpWidget(
        _host(
          anchorKey: anchorKey,
          anchorWidth: 476,
          skills: [
            _skill(
              'very-long-skill-name-for-narrow-popover-overflow-check',
              description: 'Long description that must ellipsize cleanly without overflowing',
              scope: SkillScope.project,
            ),
          ],
          onResult: (_) {},
        ),
      );

      await tester.tap(find.text('open-skills'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final popoverFinder = find.byKey(
        const ValueKey('desktop-skills-popover'),
      );
      expect(popoverFinder, findsOneWidget);

      final anchorRect = tester.getRect(find.byKey(anchorKey));
      final popoverRect = tester.getRect(popoverFinder);

      expect(popoverRect.width, closeTo(476.0, 0.1));
      expect(popoverRect.left, closeTo(anchorRect.left, 0.1));
      expect(popoverRect.right, closeTo(anchorRect.right, 0.1));
      expect(anchorRect.top - popoverRect.bottom, closeTo(8.0, 0.1));
    },
  );
}
