import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/agent/subagent_profiles.dart';
import 'package:OmniChat/core/services/chat/chat_service.dart';
import 'package:OmniChat/features/chat/widgets/chat_message_widget.dart';
import 'package:OmniChat/features/home/controllers/stream_controller.dart'
    as home_stream;
import 'package:OmniChat/l10n/app_localizations.dart';
import 'package:OmniChat/l10n/app_localizations_en.dart';

class _MutableSubagentSettings extends ChangeNotifier
    implements SettingsProvider {
  _MutableSubagentSettings(this._profiles);

  List<SubagentProfile> _profiles;

  @override
  List<SubagentProfile> get subagentProfiles =>
      List<SubagentProfile>.unmodifiable(_profiles);

  void updateProfiles(List<SubagentProfile> next) {
    _profiles = next;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const trace = <String, dynamic>{
    'status': 'max_steps',
    'profile': 'explore',
    'steps': 12,
    'toolCalls': 14,
    'tokens': 54210,
    'summarySource': 'wrap_up',
    'items': [
      {'t': 'file_grep', 'ms': 120, 'chars': 800},
    ],
    'more': 1,
  };

  testWidgets('the helper trace expands and collapses', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SubagentTraceExpander(
            trace: trace,
            color: const Color(0xFF7E7F83),
          ),
        ),
      ),
    );

    expect(find.text('Helper trace'), findsOneWidget);
    expect(find.text('Search contents'), findsNothing);

    await tester.tap(find.text('Helper trace'));
    await tester.pumpAndSettle();

    // Each child action is a compact tool card, not a monospace trace line.
    expect(find.text('Search contents'), findsOneWidget);
    expect(find.text('120 ms · 800 chars'), findsOneWidget);
    expect(find.textContaining('1 more'), findsOneWidget);

    await tester.tap(find.text('Helper trace'));
    await tester.pumpAndSettle();
    expect(find.text('Search contents'), findsNothing);
  });

  testWidgets('a running child action shows a live card', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SubagentTraceExpander(
            trace: const <String, dynamic>{
              'status': 'running',
              'profile': 'explore',
              'toolCalls': 1,
              'items': <Map<String, dynamic>>[],
              'running': 'file_read',
            },
            color: const Color(0xFF7E7F83),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Helper trace'));
    // The running spinner animates forever; pump one frame instead of
    // waiting for a settle that can never happen.
    await tester.pump();

    expect(find.text('Read file'), findsOneWidget);
    expect(find.text('Running…'), findsOneWidget);
  });

  test('StreamController merges a live trace into the spawn card', () {
    final controller = home_stream.StreamController(
      chatService: ChatService(),
      onStateChanged: () {},
      getSettingsProvider: () => throw UnimplementedError(),
      getCurrentConversationId: () => 'conversation-1',
    );
    controller.setToolParts('message-1', const [
      ToolUIPart(
        id: 'call-1',
        toolName: 'spawn_subagent',
        arguments: <String, dynamic>{},
        loading: true,
      ),
    ]);

    controller.updateToolPartExtras(
      'message-1',
      'call-1',
      subagentTrace: const <String, dynamic>{
        'status': 'running',
        'running': 'file_read',
        'items': <Map<String, dynamic>>[],
      },
    );

    final part = controller.getToolParts('message-1')!.single;
    expect(part.subagentTrace?['running'], 'file_read');
  });

  test('ToolUIPart.copyWith preserves the helper trace', () {
    const part = ToolUIPart(
      id: 'call-1',
      toolName: 'spawn_subagent',
      arguments: <String, dynamic>{},
      subagentTrace: trace,
    );

    final updated = part.copyWith(loading: false);
    expect(updated.subagentTrace, trace);
  });

  group('formatSubagentTraceSummary', () {
    final l10n = AppLocalizationsEn();

    test('resolves renamed custom profile id to its current display name', () {
      final profiles = <SubagentProfile>[
        ...SubagentProfiles.builtIns,
        const SubagentProfile(
          id: 'old_helper_name',
          name: 'Renamed Auditor',
          description: 'd',
        ),
      ];

      final summary = formatSubagentTraceSummary(
        l10n,
        const <String, dynamic>{
          'status': 'finished',
          'profile': 'old_helper_name',
          'steps': 3,
          'toolCalls': 6,
        },
        profiles: profiles,
        arguments: const <String, dynamic>{'agent': 'old_helper_name'},
      );

      expect(summary, startsWith('Renamed Auditor · '));
      expect(summary, isNot(contains('old_helper_name')));
    });

    test('resolves renamed built-in profile id to its edited display name', () {
      final profiles = SubagentProfiles.mergeWithBuiltIns(const [
        SubagentProfile(id: 'explore', name: 'Code Explorer', description: 'd'),
      ]);

      final summary = formatSubagentTraceSummary(l10n, const <String, dynamic>{
        'status': 'finished',
        'profile': 'explore',
        'steps': 1,
      }, profiles: profiles);

      expect(summary, 'Code Explorer · 1 steps');
    });

    test('uses argument agent name while loading before trace arrives', () {
      final profiles = <SubagentProfile>[
        ...SubagentProfiles.builtIns,
        const SubagentProfile(
          id: 'old_helper_name',
          name: 'Renamed Auditor',
          description: 'd',
        ),
      ];

      final summary = formatSubagentTraceSummary(
        l10n,
        const <String, dynamic>{},
        profiles: profiles,
        arguments: const <String, dynamic>{'agent': 'old_helper_name'},
      );

      expect(summary, 'Renamed Auditor');
    });

    test(
      'falls back to raw id when profile was deleted and keeps ad-hoc role',
      () {
        final deleted = formatSubagentTraceSummary(
          l10n,
          const <String, dynamic>{'profile': 'deleted_profile', 'steps': 2},
          profiles: SubagentProfiles.builtIns,
        );
        expect(deleted, 'deleted_profile · 2 steps');

        final adHoc = formatSubagentTraceSummary(
          l10n,
          const <String, dynamic>{'steps': 1},
          profiles: SubagentProfiles.builtIns,
          arguments: const <String, dynamic>{
            'role': 'Security Auditor\nLine 2',
          },
        );
        expect(adHoc, 'Security Auditor · 1 steps');
      },
    );
  });

  group('spawn_subagent tool card widget', () {
    testWidgets(
      'displays current profile name and updates reactively on rename',
      (tester) async {
        final settings = _MutableSubagentSettings(<SubagentProfile>[
          ...SubagentProfiles.builtIns,
          const SubagentProfile(
            id: 'old_helper_name',
            name: 'Renamed Auditor',
            description: 'd',
          ),
        ]);
        addTearDown(settings.dispose);

        await tester.pumpWidget(
          ChangeNotifierProvider<SettingsProvider>.value(
            value: settings,
            child: MaterialApp(
              locale: const Locale('en'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: buildToolCallItemForTest(
                  part: const ToolUIPart(
                    id: 'call-rename',
                    toolName: 'spawn_subagent',
                    arguments: <String, dynamic>{
                      'agent': 'old_helper_name',
                      'task': 'audit',
                    },
                    subagentTrace: <String, dynamic>{
                      'status': 'finished',
                      'profile': 'old_helper_name',
                      'steps': 3,
                      'toolCalls': 6,
                      'items': <Map<String, dynamic>>[],
                    },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Renamed Auditor · 3 steps · 6 calls'),
          findsOneWidget,
        );
        expect(find.textContaining('old_helper_name'), findsNothing);

        // Renaming the profile in SettingsProvider updates the card immediately.
        settings.updateProfiles(<SubagentProfile>[
          ...SubagentProfiles.builtIns,
          const SubagentProfile(
            id: 'old_helper_name',
            name: 'Final Auditor',
            description: 'd',
          ),
        ]);
        await tester.pumpAndSettle();

        expect(find.text('Final Auditor · 3 steps · 6 calls'), findsOneWidget);
        expect(find.textContaining('Renamed Auditor'), findsNothing);
      },
    );

    testWidgets(
      'shows resolved profile name while loading before any trace arrives',
      (tester) async {
        final settings = _MutableSubagentSettings(<SubagentProfile>[
          ...SubagentProfiles.builtIns,
          const SubagentProfile(
            id: 'old_helper_name',
            name: 'Final Auditor',
            description: 'd',
          ),
        ]);
        addTearDown(settings.dispose);

        await tester.pumpWidget(
          ChangeNotifierProvider<SettingsProvider>.value(
            value: settings,
            child: MaterialApp(
              locale: const Locale('en'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: buildToolCallItemForTest(
                  part: const ToolUIPart(
                    id: 'call-loading',
                    toolName: 'spawn_subagent',
                    arguments: <String, dynamic>{
                      'agent': 'old_helper_name',
                      'task': 'audit',
                    },
                    loading: true,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Final Auditor'), findsOneWidget);
        expect(find.textContaining('old_helper_name'), findsNothing);
        expect(find.byType(SubagentTraceExpander), findsNothing);
      },
    );
  });
}
