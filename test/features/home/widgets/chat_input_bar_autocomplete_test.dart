import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/models/chat_input_data.dart';
import 'package:OmniChat/core/models/conversation.dart';
import 'package:OmniChat/core/models/skill.dart';
import 'package:OmniChat/core/providers/assistant_provider.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/agent/subagent.dart';
import 'package:OmniChat/core/services/agent/subagent_profiles.dart';
import 'package:OmniChat/core/services/chat/chat_service.dart';
import 'package:OmniChat/features/home/widgets/chat_input_bar.dart';
import 'package:OmniChat/l10n/app_localizations.dart';

SkillDefinition _skill(
  String name, {
  String description = 'desc',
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

/// Only the two conversation lookups the composer's @ menu needs.
class _MentionChatService extends ChatService {
  _MentionChatService(this._conversations);

  final List<Conversation> _conversations;

  @override
  List<Conversation> getAllConversations() => _conversations;

  @override
  String? get currentConversationId => 'current';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  Future<
    ({
      SettingsProvider settings,
      TextEditingController controller,
      ChatInputBarController mediaController,
    })
  >
  pumpComposer(
    WidgetTester tester, {
    Size size = const Size(1200, 900),
    double? maxWidth,
    List<SkillDefinition> skills = const <SkillDefinition>[],
    List<Conversation>? conversations,
    bool loading = false,
    ValueChanged<ChatInputData>? onSend,
    ValueChanged<ChatInputData>? onQueue,
    ValueChanged<String>? onSendNow,
    VoidCallback? onRequestRefreshSkills,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final settings = SettingsProvider();
    final controller = TextEditingController();
    final mediaController = ChatInputBarController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
          ChangeNotifierProvider(create: (_) => AssistantProvider()),
          if (conversations != null)
            ChangeNotifierProvider<ChatService>(
              create: (_) => _MentionChatService(conversations),
            ),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: maxWidth ?? double.infinity,
                ),
                child: ChatInputBar(
                  controller: controller,
                  mediaController: mediaController,
                  loading: loading,
                  autocompleteSkills: skills,
                  onRequestRefreshSkills: onRequestRefreshSkills,
                  onSend: onSend,
                  onQueue: onQueue,
                  onSendNow: onSendNow,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return (
      settings: settings,
      controller: controller,
      mediaController: mediaController,
    );
  }

  testWidgets(
    'typing / opens skills menu, filters, and inserts /skill <name> on tap',
    (tester) async {
      var refreshCalls = 0;
      final skills = [
        _skill(
          'deep-research',
          description: 'Multi-angle research',
          scope: SkillScope.project,
        ),
        _skill('tw-translator', description: 'Traditional Chinese translation'),
      ];
      final env = await pumpComposer(
        tester,
        skills: skills,
        onRequestRefreshSkills: () => refreshCalls++,
      );

      await tester.enterText(find.byType(TextField), '/');
      await tester.pump();

      expect(
        find.byKey(const ValueKey('composer-autocomplete-menu')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('composer-autocomplete-skill-deep-research')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('composer-autocomplete-skill-tw-translator')),
        findsOneWidget,
      );
      expect(refreshCalls, 1);

      await tester.enterText(find.byType(TextField), '/tw');
      await tester.pump();

      expect(
        find.byKey(const ValueKey('composer-autocomplete-skill-deep-research')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('composer-autocomplete-skill-tw-translator')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey('composer-autocomplete-skill-tw-translator')),
      );
      await tester.pump();

      expect(env.controller.text, '/skill tw-translator ');
      expect(
        env.controller.selection.baseOffset,
        '/skill tw-translator '.length,
      );
      expect(
        find.byKey(const ValueKey('composer-autocomplete-menu')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'typing @ opens subagent menu with Read-only and Custom pills and inserts @id',
    (tester) async {
      final env = await pumpComposer(tester);
      await env.settings.setSubagentProfiles([
        ...SubagentProfiles.builtIns,
        const SubagentProfile(
          id: 'architect',
          name: 'Architect',
          description: 'System design advisor',
          readOnly: true,
          builtIn: false,
        ),
      ]);
      await tester.pump();

      await tester.enterText(find.byType(TextField), '@');
      await tester.pump();

      expect(
        find.byKey(const ValueKey('composer-autocomplete-menu')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('composer-autocomplete-subagent-general')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('composer-autocomplete-subagent-explore')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('composer-autocomplete-subagent-architect')),
        findsOneWidget,
      );
      expect(find.text('Read-only'), findsWidgets);
      expect(find.text('Custom'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '@arch');
      await tester.pump();

      expect(
        find.byKey(const ValueKey('composer-autocomplete-subagent-architect')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('composer-autocomplete-subagent-general')),
        findsNothing,
      );

      await tester.tap(
        find.byKey(const ValueKey('composer-autocomplete-subagent-architect')),
      );
      await tester.pump();

      expect(env.controller.text, '@architect ');
      expect(
        find.byKey(const ValueKey('composer-autocomplete-menu')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'typing @ does not open menu when subagent master toggle is OFF',
    (tester) async {
      final env = await pumpComposer(tester);
      await env.settings.setWorkspaceToolEnabled(spawnSubagentToolName, false);
      await tester.pump();

      await tester.enterText(find.byType(TextField), '@');
      await tester.pump();

      expect(
        find.byKey(const ValueKey('composer-autocomplete-menu')),
        findsNothing,
      );

      // Turning it back ON restores the menu when @ is typed.
      await env.settings.setWorkspaceToolEnabled(spawnSubagentToolName, true);
      await tester.pump();
      expect(
        find.byKey(const ValueKey('composer-autocomplete-menu')),
        findsOneWidget,
      );

      // Turning it OFF while open hides it immediately.
      await env.settings.setWorkspaceToolEnabled(spawnSubagentToolName, false);
      await tester.pump();
      expect(
        find.byKey(const ValueKey('composer-autocomplete-menu')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'typing @ offers a Conversations entry that opens the reference menu',
    (tester) async {
      final env = await pumpComposer(
        tester,
        conversations: <Conversation>[
          Conversation(
            id: 'c1',
            title: 'Design talk',
            updatedAt: DateTime(2026, 1, 2),
          ),
          Conversation(
            id: 'current',
            title: 'Current chat',
            updatedAt: DateTime(2026, 1, 3),
          ),
        ],
      );
      await env.settings.setSubagentProfiles(SubagentProfiles.builtIns);
      await tester.pump();

      await tester.enterText(find.byType(TextField), '@');
      await tester.pump();

      final entry = find.byKey(
        const ValueKey('composer-autocomplete-conversations-entry'),
      );
      expect(entry, findsOneWidget);
      // The entry sits above the profiles, not in place of them.
      expect(
        find.byKey(const ValueKey('composer-autocomplete-subagent-general')),
        findsOneWidget,
      );

      await tester.tap(entry);
      await tester.pump();
      await tester.pump();

      // The token becomes the real conversation trigger, and the current
      // conversation is never offered.
      expect(env.controller.text, '@conv:');
      expect(
        find.byKey(const ValueKey('composer-autocomplete-conversation-c1')),
        findsOneWidget,
      );
      expect(
        find.byKey(
          const ValueKey('composer-autocomplete-conversation-current'),
        ),
        findsNothing,
      );

      await tester.tap(
        find.byKey(const ValueKey('composer-autocomplete-conversation-c1')),
      );
      await tester.pump();

      expect(env.controller.text, '@conv:Design talk ');
    },
  );

  testWidgets(
    'Enter on the Conversations entry opens the reference menu instead of inserting a profile',
    (tester) async {
      final env = await pumpComposer(
        tester,
        conversations: <Conversation>[
          Conversation(id: 'c1', title: 'Design talk'),
          Conversation(id: 'current', title: 'Current chat'),
        ],
      );
      await env.settings.setSubagentProfiles(SubagentProfiles.builtIns);
      await tester.pump();

      await tester.enterText(find.byType(TextField), '@');
      await tester.pump();
      expect(
        find.byKey(const ValueKey('composer-autocomplete-conversations-entry')),
        findsOneWidget,
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.pump();

      expect(env.controller.text, '@conv:');
      expect(
        find.byKey(const ValueKey('composer-autocomplete-conversation-c1')),
        findsOneWidget,
      );
    },
  );

  testWidgets('the Conversations entry follows the typed @ query', (
    tester,
  ) async {
    final env = await pumpComposer(
      tester,
      conversations: <Conversation>[
        Conversation(id: 'c1', title: 'Design talk'),
        Conversation(id: 'current', title: 'Current chat'),
      ],
    );
    await env.settings.setSubagentProfiles(SubagentProfiles.builtIns);
    await tester.pump();

    final entry = find.byKey(
      const ValueKey('composer-autocomplete-conversations-entry'),
    );

    await tester.enterText(find.byType(TextField), '@con');
    await tester.pump();
    expect(entry, findsOneWidget);

    await tester.enterText(find.byType(TextField), '@zzz');
    await tester.pump();
    expect(entry, findsNothing);
    expect(find.text('No matching subagents'), findsOneWidget);
  });

  testWidgets(
    'ArrowDown past the Conversations entry selects the first profile',
    (tester) async {
      final env = await pumpComposer(
        tester,
        conversations: <Conversation>[
          Conversation(id: 'c1', title: 'Design talk'),
          Conversation(id: 'current', title: 'Current chat'),
        ],
      );
      await env.settings.setSubagentProfiles(SubagentProfiles.builtIns);
      await tester.pump();

      await tester.enterText(find.byType(TextField), '@');
      await tester.pump();

      // Row 0 is the Conversations entry; one ArrowDown lands on the first
      // built-in profile, so Enter inserts it instead of pivoting.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(env.controller.text, '@general ');
    },
  );

  testWidgets(
    'the Conversations entry renders and opens the reference menu on mobile',
    (tester) async {
      final env = await pumpComposer(
        tester,
        size: const Size(390, 844),
        conversations: <Conversation>[
          Conversation(id: 'c1', title: 'Design talk'),
          Conversation(id: 'current', title: 'Current chat'),
        ],
      );
      await env.settings.setSubagentProfiles(SubagentProfiles.builtIns);
      await tester.pump();

      await tester.enterText(find.byType(TextField), '@');
      await tester.pump();

      final entry = find.byKey(
        const ValueKey('composer-autocomplete-conversations-entry'),
      );
      expect(entry, findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(entry);
      await tester.pump();
      await tester.pump();

      expect(env.controller.text, '@conv:');
      expect(
        find.byKey(const ValueKey('composer-autocomplete-conversation-c1')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'keyboard ArrowDown/ArrowUp/Enter/Tab/Escape control autocomplete without triggering send',
    (tester) async {
      ChatInputData? sent;
      final skills = [_skill('alpha'), _skill('beta'), _skill('gamma')];
      final env = await pumpComposer(
        tester,
        skills: skills,
        onSend: (data) => sent = data,
      );

      await tester.enterText(find.byType(TextField), '/');
      await tester.pump();

      // ArrowDown moves selection from alpha (0) -> beta (1); Enter accepts beta without sending.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(sent, isNull);
      expect(env.controller.text, '/skill beta ');

      // Test ArrowUp wrap-around (0 -> last) + Tab acceptance.
      await tester.enterText(find.byType(TextField), '/');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      expect(env.controller.text, '/skill gamma ');

      // Test Escape dismissal, then typing updates dismissal key cleanly.
      await tester.enterText(find.byType(TextField), '/a');
      await tester.pump();
      expect(
        find.byKey(const ValueKey('composer-autocomplete-menu')),
        findsOneWidget,
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(
        find.byKey(const ValueKey('composer-autocomplete-menu')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Ctrl+Enter while running steers instead of accepting autocomplete',
    (tester) async {
      String? steered;
      ChatInputData? queued;
      final env = await pumpComposer(
        tester,
        loading: true,
        onQueue: (d) => queued = d,
        onSendNow: (text) => steered = text,
      );

      await tester.enterText(find.byType(TextField), '@exp');
      await tester.pump();
      expect(
        find.byKey(const ValueKey('composer-autocomplete-menu')),
        findsOneWidget,
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();

      // @exp is a leading delegation -> falls back to queue per SendNow gate, NOT autocomplete insert.
      expect(steered, isNull);
      expect(queued?.text, '@exp');
      expect(env.controller.text, isEmpty);
    },
  );

  testWidgets(
    'narrow mobile layout renders inline menu and shows empty states',
    (tester) async {
      final env = await pumpComposer(
        tester,
        size: const Size(390, 844),
        skills: [_skill('deep-research', description: 'Research helper')],
      );

      await tester.enterText(find.byType(TextField), '/zzz');
      await tester.pump();

      expect(
        find.byKey(const ValueKey('composer-autocomplete-menu')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('composer-autocomplete-empty')),
        findsOneWidget,
      );
      expect(find.text('No matching skills'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '@zzz');
      await tester.pump();

      expect(
        find.byKey(const ValueKey('composer-autocomplete-empty')),
        findsOneWidget,
      );
      expect(find.text('No matching subagents'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '@explore');
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey('composer-autocomplete-subagent-explore')),
      );
      await tester.pump();
      expect(env.controller.text, '@explore ');
    },
  );

  testWidgets(
    'long skill names and long custom subagent ids render without overflow on narrow tablet and mobile',
    (tester) async {
      final longSkill = _skill(
        'very-long-skill-name-exceeding-normal-width-for-overflow-check-60',
        description: 'Very detailed description that should truncate cleanly on narrow viewports',
        scope: SkillScope.project,
      );
      const longSubagent = SubagentProfile(
        id: 'very_long_custom_subagent_profile_35',
        name:
            'Extremely Long Custom Subagent Profile Name For Testing Overflow',
        description: 'Another long description that should truncate cleanly',
        readOnly: true,
        builtIn: false,
      );

      // Narrow tablet/desktop layout (480px < AppBreakpoints.tablet? Check 640px for desktop row)
      final desktopEnv = await pumpComposer(
        tester,
        size: const Size(640, 800),
        skills: [longSkill],
      );
      await desktopEnv.settings.setSubagentProfiles([longSubagent]);
      await tester.pump();

      await tester.enterText(find.byType(TextField), '/');
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(ValueKey('composer-autocomplete-skill-${longSkill.name}')),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextField), '@');
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(
          ValueKey('composer-autocomplete-subagent-${longSubagent.id}'),
        ),
        findsOneWidget,
      );

      // Narrow mobile layout (360px)
      final mobileEnv = await pumpComposer(
        tester,
        size: const Size(360, 800),
        skills: [longSkill],
        conversations: <Conversation>[
          Conversation(id: 'c1', title: 'Design talk'),
          Conversation(id: 'current', title: 'Current chat'),
        ],
      );
      await mobileEnv.settings.setSubagentProfiles([longSubagent]);
      await tester.pump();

      await tester.enterText(find.byType(TextField), '/');
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.enterText(find.byType(TextField), '@');
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'dismissAutocomplete hides menu and description matches highlight in rich text',
    (tester) async {
      final skills = [
        _skill(
          'alpha',
          description: 'Performs specialized quantum diagnostics',
        ),
      ];
      final env = await pumpComposer(tester, skills: skills);

      await tester.enterText(find.byType(TextField), '/quant');
      await tester.pump();

      expect(
        find.byKey(const ValueKey('composer-autocomplete-menu')),
        findsOneWidget,
      );
      // Description match uses Text.rich to highlight `quant`.
      final richMatches = tester
          .widgetList<Text>(
            find.descendant(
              of: find.byKey(
                const ValueKey('composer-autocomplete-skill-alpha'),
              ),
              matching: find.byType(Text),
            ),
          )
          .where((t) => t.textSpan != null)
          .toList();
      expect(richMatches, isNotEmpty);

      env.mediaController.dismissAutocomplete();
      await tester.pump();
      expect(
        find.byKey(const ValueKey('composer-autocomplete-menu')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Option A geometry (desktop): menu matches 836px capsule, floats 8px above, and uses 14px radius with outer shadow',
    (tester) async {
      final skills = [
        _skill('deep-research', description: 'Multi-angle research'),
      ];

      final desktopEnv = await pumpComposer(
        tester,
        size: const Size(1200, 900),
        maxWidth: 860,
        skills: skills,
      );

      await tester.enterText(find.byType(TextField), '/');
      await tester.pump();

      final desktopMenuFinder = find.byKey(
        const ValueKey('composer-autocomplete-menu'),
      );
      expect(desktopMenuFinder, findsOneWidget);

      final anchorKey = desktopEnv.mediaController.composerAnchorKey;
      expect(anchorKey, isNotNull);
      final desktopAnchorBox =
          anchorKey!.currentContext!.findRenderObject()! as RenderBox;
      final desktopAnchorRect =
          desktopAnchorBox.localToGlobal(Offset.zero) & desktopAnchorBox.size;
      final desktopMenuRect = tester.getRect(desktopMenuFinder);

      expect(desktopAnchorRect.width, closeTo(836.0, 0.1));
      expect(desktopMenuRect.width, closeTo(836.0, 0.1));
      expect(desktopMenuRect.left, closeTo(desktopAnchorRect.left, 0.1));
      expect(desktopMenuRect.right, closeTo(desktopAnchorRect.right, 0.1));
      expect(
        desktopAnchorRect.top - desktopMenuRect.bottom,
        closeTo(8.0, 0.1),
      );

      final desktopClip = tester.widget<ClipRRect>(
        find
            .descendant(
              of: desktopMenuFinder,
              matching: find.byType(ClipRRect),
            )
            .first,
      );
      expect(
        desktopClip.borderRadius,
        const BorderRadius.all(Radius.circular(14)),
      );

      final shadowBox = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: desktopMenuFinder,
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      final decoration = shadowBox.decoration as BoxDecoration;
      expect(decoration.boxShadow, isNotNull);
      expect(decoration.boxShadow!.single.offset, Offset.zero);
      expect(decoration.boxShadow!.single.blurStyle, BlurStyle.outer);
    },
  );

  testWidgets(
    'Option A geometry (mobile): menu matches 366px capsule and floats 8px above',
    (tester) async {
      final skills = [
        _skill('deep-research', description: 'Multi-angle research'),
      ];

      final mobileEnv = await pumpComposer(
        tester,
        size: const Size(390, 844),
        skills: skills,
      );
      await mobileEnv.settings.setSubagentProfiles(SubagentProfiles.builtIns);
      await tester.pump();

      await tester.enterText(find.byType(TextField), '@');
      await tester.pump();

      final mobileMenuFinder = find.byKey(
        const ValueKey('composer-autocomplete-menu'),
      );
      expect(mobileMenuFinder, findsOneWidget);

      final mobileAnchorBox =
          mobileEnv.mediaController.composerAnchorKey!.currentContext!
              .findRenderObject()! as RenderBox;
      final mobileAnchorRect =
          mobileAnchorBox.localToGlobal(Offset.zero) & mobileAnchorBox.size;
      final mobileMenuRect = tester.getRect(mobileMenuFinder);

      expect(mobileAnchorRect.width, closeTo(366.0, 0.1));
      expect(mobileMenuRect.width, closeTo(366.0, 0.1));
      expect(mobileMenuRect.left, closeTo(mobileAnchorRect.left, 0.1));
      expect(mobileMenuRect.right, closeTo(mobileAnchorRect.right, 0.1));
      expect(
        mobileAnchorRect.top - mobileMenuRect.bottom,
        closeTo(8.0, 0.1),
      );
    },
  );

  testWidgets(
    'Option A geometry: open autocomplete menu resizes immediately when composer width changes',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final settings = SettingsProvider();
      final controller = TextEditingController();
      final mediaController = ChatInputBarController();
      final widthNotifier = ValueNotifier<double>(860.0);
      addTearDown(controller.dispose);
      addTearDown(widthNotifier.dispose);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SettingsProvider>.value(value: settings),
            ChangeNotifierProvider(create: (_) => AssistantProvider()),
          ],
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: ValueListenableBuilder<double>(
                  valueListenable: widthNotifier,
                  builder: (context, maxWidth, _) {
                    return ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxWidth),
                      child: ChatInputBar(
                        controller: controller,
                        mediaController: mediaController,
                        autocompleteSkills: [_skill('deep-research')],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.enterText(find.byType(TextField), '/');
      await tester.pump();

      final menuFinder = find.byKey(
        const ValueKey('composer-autocomplete-menu'),
      );
      expect(tester.getRect(menuFinder).width, closeTo(836.0, 0.1));

      // Simulate desktop sidebar opening without MediaQuery.size changing.
      widthNotifier.value = 640.0;
      await tester.pump();

      final anchorBox =
          mediaController.composerAnchorKey!.currentContext!
              .findRenderObject()! as RenderBox;
      final anchorRect = anchorBox.localToGlobal(Offset.zero) & anchorBox.size;
      final resizedMenuRect = tester.getRect(menuFinder);

      expect(anchorRect.width, closeTo(616.0, 0.1));
      expect(resizedMenuRect.width, closeTo(616.0, 0.1));
      expect(resizedMenuRect.left, closeTo(anchorRect.left, 0.1));
      expect(resizedMenuRect.right, closeTo(anchorRect.right, 0.1));
    },
  );
}
