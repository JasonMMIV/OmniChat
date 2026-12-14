import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/models/chat_input_data.dart';
import 'package:OmniChat/core/models/skill.dart';
import 'package:OmniChat/core/providers/assistant_provider.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/chat/turn_queue/turn_queue.dart';
import 'package:OmniChat/features/home/widgets/chat_input_bar.dart';
import 'package:OmniChat/features/home/widgets/message_queue_dock.dart';
import 'package:OmniChat/l10n/app_localizations.dart';

void _mockClipboardText(WidgetTester tester, String clipboardText) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.getData') {
        return <String, dynamic>{'text': clipboardText};
      }
      if (call.method == 'Clipboard.setData') {
        return null;
      }
      return null;
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  Future<({TextEditingController controller, FocusNode focusNode})> pumpBar(
    WidgetTester tester, {
    TargetPlatform platform = TargetPlatform.windows,
    ValueChanged<ChatInputData>? onSend,
    List<SkillDefinition> skills = const <SkillDefinition>[],
  }) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // Stub desktop image/file clipboard channel so tests don't hang on unmocked platform calls.
    const appClipboardChannel = MethodChannel('app.clipboard');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      appClipboardChannel,
      (call) async => const <String>[],
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        appClipboardChannel,
        null,
      ),
    );

    final controller = TextEditingController();
    final focusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SettingsProvider()),
          ChangeNotifierProvider(create: (_) => AssistantProvider()),
        ],
        child: MaterialApp(
          theme: ThemeData(platform: platform),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ChatInputBar(
              controller: controller,
              focusNode: focusNode,
              autocompleteSkills: skills,
              onSend: onSend,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return (controller: controller, focusNode: focusNode);
  }

  testWidgets(
    'Bopomofo IME composition ignores keyV/Enter/Tab/Escape and suppresses autocomplete',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      try {
        _mockClipboardText(tester, 'CLIPBOARD_PAYLOAD');
        var sendCalls = 0;
        final env = await pumpBar(
          tester,
          onSend: (_) => sendCalls++,
          skills: [
            SkillDefinition(
              name: 'test-skill',
              description: 'desc',
              content: '# test',
              filePath: '/skills/test-skill/SKILL.md',
              scope: SkillScope.global,
            ),
          ],
        );

        await tester.tap(find.byType(TextField));
        await tester.pump();

        env.controller.value = const TextEditingValue(
          text: '/ㄊ',
          selection: TextSelection.collapsed(offset: 2),
          composing: TextRange(start: 1, end: 2),
        );
        await tester.pump();

        // Autocomplete must stay hidden while IME composing is active.
        expect(
          find.byKey(const ValueKey('composer-autocomplete-menu')),
          findsNothing,
        );

        // Sending KeyV (Bopomofo `ㄒ`) and Enter while composing must NOT paste or send.
        await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();

        expect(env.controller.text, '/ㄊ');
        expect(sendCalls, 0);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );

  testWidgets(
    'PasteTextIntent via Ctrl+V is ignored during composition and inserts cleanly at caret when committed',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      try {
        _mockClipboardText(tester, 'CLIPBOARD_PAYLOAD');
        final env = await pumpBar(tester);

        await tester.tap(find.byType(TextField));
        await tester.pump();

        // 1) Active IME composition: Ctrl+V does NOT overwrite/paste.
        env.controller.value = const TextEditingValue(
          text: 'hello ㄒ',
          selection: TextSelection.collapsed(offset: 7),
          composing: TextRange(start: 6, end: 7),
        );
        await tester.pump();

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(env.controller.text, 'hello ㄒ');

        // 2) Committed text: Ctrl+V inserts clipboard text cleanly at caret once.
        env.controller.value = const TextEditingValue(
          text: 'hello world',
          selection: TextSelection.collapsed(offset: 6),
          composing: TextRange.empty,
        );
        await tester.pump();

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(env.controller.text, 'hello CLIPBOARD_PAYLOADworld');
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );

  testWidgets(
    'Overlapping Ctrl+V while async clipboard read is pending pastes only once',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      try {
        final completer = Completer<String>();
        var getDataCalls = 0;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.getData') {
              getDataCalls++;
              final text = await completer.future;
              return <String, dynamic>{'text': text};
            }
            return null;
          },
        );

        final env = await pumpBar(tester);
        await tester.tap(find.byType(TextField));
        await tester.pump();

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pump();

        completer.complete('ONCE_ONLY');
        await tester.pumpAndSettle();

        expect(getDataCalls, 1);
        expect(env.controller.text, 'ONCE_ONLY');
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );

  testWidgets(
    'Windows lifecycle inactive/resumed does not unfocus the composer',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      try {
        final env = await pumpBar(tester, platform: TargetPlatform.windows);
        await tester.tap(find.byType(TextField));
        await tester.pump();
        expect(env.focusNode.hasFocus, isTrue);

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        await tester.pump();
        expect(env.focusNode.hasFocus, isTrue);

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        expect(env.focusNode.hasFocus, isTrue);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );

  testWidgets(
    'MessageQueueDock editor ignores Enter during active IME composition',
    (tester) async {
      String? committed;
      final queued = QueuedMessage(
        id: 'q1',
        conversationId: 'c1',
        input: const ChatInputData(text: 'original'),
        createdAt: DateTime(2026, 12, 9),
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: MessageQueueDock(
              items: [queued],
              paused: false,
              onEdit: (id, text) => committed = text,
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('original'));
      await tester.pump();

      final field = tester.widget<TextField>(find.byType(TextField));
      field.controller!.value = const TextEditingValue(
        text: 'originalㄒ',
        selection: TextSelection.collapsed(offset: 9),
        composing: TextRange(start: 8, end: 9),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(committed, isNull);
    },
  );
}
