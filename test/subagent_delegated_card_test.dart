import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/agent/subagent_profiles.dart';
import 'package:OmniChat/features/chat/widgets/chat_message_widget.dart';
import 'package:OmniChat/icons/lucide_adapter.dart';
import 'package:OmniChat/l10n/app_localizations.dart';

class _FakeSettings extends ChangeNotifier implements SettingsProvider {
  _FakeSettings({List<SubagentProfile>? profiles})
    : _profiles = profiles ?? SubagentProfiles.builtIns;

  final List<SubagentProfile> _profiles;

  @override
  List<SubagentProfile> get subagentProfiles => _profiles;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('delegated card names the profile and continues its session', (
    tester,
  ) async {
    final settings = _FakeSettings();
    addTearDown(settings.dispose);
    String? continuedProfile;
    String? continuedSession;

    await tester.pumpWidget(
      ChangeNotifierProvider<SettingsProvider>.value(
        value: settings,
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: DelegatedSubagentCard(
              part: const ToolUIPart(
                id: 'delegate-1',
                toolName: 'delegate_subagent',
                arguments: <String, dynamic>{'agent': 'explore'},
                content: '{"type":"subagent_result"}',
                subagentTrace: <String, dynamic>{
                  'status': 'finished',
                  'profile': 'explore',
                  'sessionId': 'session-1',
                  'toolCalls': 1,
                  'items': <Map<String, dynamic>>[
                    {'t': 'file_read', 'ms': 20, 'chars': 40},
                  ],
                },
              ),
              onContinueSubagent: (profile, session) {
                continuedProfile = profile;
                continuedSession = session;
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Delegated to Explore'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
    expect(find.byIcon(Lucide.UsersRoundCollaboration), findsOneWidget);
    expect(find.byIcon(Lucide.CornerDownRight), findsOneWidget);
    expect(find.byIcon(Lucide.Bot), findsNothing);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(continuedProfile, 'explore');
    expect(continuedSession, 'session-1');
  });

  testWidgets(
    'delegated card shows renamed custom profile name while continuing by id',
    (tester) async {
      final settings = _FakeSettings(
        profiles: <SubagentProfile>[
          ...SubagentProfiles.builtIns,
          const SubagentProfile(
            id: 'old_helper_name',
            name: 'Renamed Auditor',
            description: 'd',
          ),
        ],
      );
      addTearDown(settings.dispose);
      String? continuedProfile;

      await tester.pumpWidget(
        ChangeNotifierProvider<SettingsProvider>.value(
          value: settings,
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: DelegatedSubagentCard(
                part: const ToolUIPart(
                  id: 'delegate-2',
                  toolName: 'delegate_subagent',
                  arguments: <String, dynamic>{'agent': 'old_helper_name'},
                  content: '{"type":"subagent_result"}',
                  subagentTrace: <String, dynamic>{
                    'status': 'finished',
                    'profile': 'old_helper_name',
                    'sessionId': 'session-2',
                    'toolCalls': 0,
                    'items': <Map<String, dynamic>>[],
                  },
                ),
                onContinueSubagent: (profile, _) => continuedProfile = profile,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Delegated to Renamed Auditor'), findsOneWidget);
      expect(find.textContaining('old_helper_name'), findsNothing);

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(continuedProfile, 'old_helper_name');
    },
  );
}
