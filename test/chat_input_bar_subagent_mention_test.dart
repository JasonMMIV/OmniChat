import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/models/conversation.dart';
import 'package:OmniChat/core/providers/assistant_provider.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/chat/chat_service.dart';
import 'package:OmniChat/features/home/widgets/chat_input_bar.dart';
import 'package:OmniChat/l10n/app_localizations.dart';

/// Only the two conversation lookups the composer needs.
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

  testWidgets('inserting a profile mention puts @id at the cursor', (
    tester,
  ) async {
    final text = TextEditingController();
    final media = ChatInputBarController();
    addTearDown(text.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SettingsProvider()),
          ChangeNotifierProvider(create: (_) => AssistantProvider()),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ChatInputBar(
              controller: text,
              mediaController: media,
              loading: false,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    media.insertSubagentMention('explore');
    await tester.pump();

    expect(text.text, '@explore ');
    expect(text.selection.baseOffset, '@explore '.length);
  });

  testWidgets('inserting another profile replaces the leading mention', (
    tester,
  ) async {
    final text = TextEditingController(text: '@explore old task');
    final media = ChatInputBarController();
    addTearDown(text.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SettingsProvider()),
          ChangeNotifierProvider(create: (_) => AssistantProvider()),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ChatInputBar(
              controller: text,
              mediaController: media,
              loading: false,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    media.insertSubagentMention('reviewer');
    await tester.pump();

    expect(text.text, '@reviewer old task');
  });

  testWidgets('inserting the same mention twice does not duplicate it', (
    tester,
  ) async {
    final text = TextEditingController();
    final media = ChatInputBarController();
    addTearDown(text.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SettingsProvider()),
          ChangeNotifierProvider(create: (_) => AssistantProvider()),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ChatInputBar(
              controller: text,
              mediaController: media,
              loading: false,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    media.insertSubagentMention('explore');
    media.insertSubagentMention('explore');
    await tester.pump();

    expect(text.text, '@explore ');
  });

  testWidgets('a leading @conv: reference is not replaced by a profile pick', (
    tester,
  ) async {
    final text = TextEditingController(text: '@conv:Design talk');
    final media = ChatInputBarController();
    addTearDown(text.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SettingsProvider()),
          ChangeNotifierProvider(create: (_) => AssistantProvider()),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ChatInputBar(
              controller: text,
              mediaController: media,
              loading: false,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    media.insertSubagentMention('reviewer');
    await tester.pump();

    // The reference survives; the profile mention is inserted at the caret
    // (end of the text) instead of rewriting `@conv` into `@reviewer`.
    expect(text.text, '@conv:Design talk @reviewer ');
  });

  testWidgets('typing @conv: lists conversations and inserts the title token', (
    tester,
  ) async {
    final text = TextEditingController();
    final media = ChatInputBarController();
    final focus = FocusNode();
    addTearDown(text.dispose);
    addTearDown(focus.dispose);

    final conversations = <Conversation>[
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
    ];

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SettingsProvider()),
          ChangeNotifierProvider(create: (_) => AssistantProvider()),
          ChangeNotifierProvider<ChatService>(
            create: (_) => _MentionChatService(conversations),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ChatInputBar(
              controller: text,
              mediaController: media,
              focusNode: focus,
              loading: false,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    focus.requestFocus();
    await tester.pump();
    text.value = const TextEditingValue(
      text: '@conv:Desi',
      selection: TextSelection.collapsed(offset: 10),
    );
    await tester.pump();
    await tester.pump();

    expect(
      find.byKey(const ValueKey('composer-autocomplete-conversation-c1')),
      findsOneWidget,
    );
    // The current conversation is never offered.
    expect(
      find.byKey(const ValueKey('composer-autocomplete-conversation-current')),
      findsNothing,
    );

    // The floating panel sits above the field; drive the row's own tap
    // callback instead of a geometry-dependent hit test.
    tester
        .widget<GestureDetector>(
          find.byKey(const ValueKey('composer-autocomplete-conversation-c1')),
        )
        .onTap!();
    await tester.pump();

    expect(text.text, '@conv:Design talk ');
  });
}
