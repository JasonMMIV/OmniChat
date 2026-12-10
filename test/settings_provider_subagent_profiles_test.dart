import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/agent/subagent_profiles.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('subagent max concurrency (PR 4)', () {
    test('defaults to 1 and survives a reload', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final settings = SettingsProvider();
      await pumpEventQueue(times: 20);
      expect(settings.subagentMaxConcurrency, 1);

      await settings.setSubagentMaxConcurrency(3);
      expect(settings.subagentMaxConcurrency, 3);

      final reloaded = SettingsProvider();
      await pumpEventQueue(times: 20);
      expect(reloaded.subagentMaxConcurrency, 3);
    });

    test('clamps out-of-range values to 1..3', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'subagent_max_concurrency_v1': 9,
      });
      final settings = SettingsProvider();
      await pumpEventQueue(times: 20);
      expect(settings.subagentMaxConcurrency, 3);

      await settings.setSubagentMaxConcurrency(0);
      expect(settings.subagentMaxConcurrency, 1);
      await settings.setSubagentMaxConcurrency(-5);
      expect(settings.subagentMaxConcurrency, 1);
    });

    test('clone copies the ceiling', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'subagent_max_concurrency_v1': 2,
      });
      final settings = SettingsProvider();
      await pumpEventQueue(times: 20);
      expect(settings.copyWith().subagentMaxConcurrency, 2);
    });
  });

  group('subagent profiles persistence (P1-1)', () {
    test('stored profiles merge with the built-ins on load', () async {
      SharedPreferences.setMockInitialValues({
        'subagent_profiles_v1': jsonEncode([
          {
            'id': 'my-reviewer',
            'name': 'My reviewer',
            'description': 'custom',
            'instructions': 'review only',
            'readOnly': true,
            'providerKey': 'openai',
            'modelId': 'gpt-4o',
            'maxSteps': 9,
          },
        ]),
      });

      final settings = SettingsProvider();
      await pumpEventQueue(times: 20);

      expect(
        settings.subagentProfiles.map((p) => p.id),
        contains('my-reviewer'),
      );
      expect(
        settings.subagentProfiles.map((p) => p.id),
        containsAll(SubagentProfiles.builtIns.map((p) => p.id)),
      );
      final custom = settings.subagentProfiles.firstWhere(
        (p) => p.id == 'my-reviewer',
      );
      expect(custom.readOnly, isTrue);
      expect(custom.providerKey, 'openai');
      expect(custom.modelId, 'gpt-4o');
    });

    test('legacy browser_use maxSteps=16 is cleared once on load', () async {
      SharedPreferences.setMockInitialValues({
        'subagent_profiles_v1': jsonEncode([
          {
            'id': 'browser_use',
            'name': 'Browser Use',
            'description': 'legacy',
            'instructions': 'legacy prompt',
            'maxSteps': 16,
          },
        ]),
      });

      final settings = SettingsProvider();
      await pumpEventQueue(times: 20);

      final browser = settings.subagentProfiles.firstWhere(
        (p) => p.id == 'browser_use',
      );
      expect(browser.maxSteps, isNull);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('subagent_browser_steps_v2'), isTrue);
      final stored =
          jsonDecode(prefs.getString('subagent_profiles_v1')!) as List;
      final storedBrowser = stored.firstWhere(
        (entry) => (entry as Map)['id'] == 'browser_use',
      ) as Map;
      expect(storedBrowser.containsKey('maxSteps'), isFalse);
    });

    test('a deliberate browser_use maxSteps=16 survives the cleanup', () async {
      SharedPreferences.setMockInitialValues({
        'subagent_browser_steps_v2': true,
        'subagent_profiles_v1': jsonEncode([
          {
            'id': 'browser_use',
            'name': 'Browser Use',
            'description': 'edited',
            'maxSteps': 16,
          },
        ]),
      });

      final settings = SettingsProvider();
      await pumpEventQueue(times: 20);

      final browser = settings.subagentProfiles.firstWhere(
        (p) => p.id == 'browser_use',
      );
      expect(browser.maxSteps, 16);
    });

    test('a malformed payload falls back to the built-ins', () async {
      SharedPreferences.setMockInitialValues({
        'subagent_profiles_v1': '{not json',
      });

      final settings = SettingsProvider();
      await pumpEventQueue(times: 20);

      expect(
        settings.subagentProfiles.map((p) => p.id).toList(),
        SubagentProfiles.builtIns.map((p) => p.id).toList(),
      );
    });

    test('setSubagentProfiles persists the merged list', () async {
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsProvider();
      await pumpEventQueue(times: 20);

      await settings.setSubagentProfiles([
        const SubagentProfile(
          id: 'persisted',
          name: 'Persisted',
          description: 'd',
          instructions: 'i',
          maxSteps: 4,
        ),
      ]);

      final prefs = await SharedPreferences.getInstance();
      final stored =
          jsonDecode(prefs.getString('subagent_profiles_v1')!) as List;
      final ids = stored.map((e) => (e as Map)['id']).toList();
      expect(ids, contains('persisted'));
      expect(ids, containsAll(SubagentProfiles.builtIns.map((p) => p.id)));
    });

    test('read-only profiles cannot persist write tools', () async {
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsProvider();
      await pumpEventQueue(times: 20);

      await settings.setSubagentProfiles([
        const SubagentProfile(
          id: 'ro',
          name: 'RO',
          description: 'd',
          readOnly: true,
          allowedTools: {'file_read', 'file_append', 'file_write'},
        ),
      ]);

      final stored = settings.subagentProfiles.firstWhere((p) => p.id == 'ro');
      expect(stored.allowedTools, contains('file_read'));
      expect(stored.allowedTools, isNot(contains('file_append')));
      expect(stored.allowedTools, isNot(contains('file_write')));
    });

    test('invalid entries are dropped and the list stays capped', () async {
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsProvider();
      await pumpEventQueue(times: 20);

      final profiles = <SubagentProfile>[
        const SubagentProfile(id: 'valid', name: 'Valid', description: 'd'),
        const SubagentProfile(id: 'empty-name', name: '  ', description: 'd'),
        const SubagentProfile(id: 'bad budget', name: 'Bad', description: 'd'),
        for (var i = 0; i < 30; i++)
          SubagentProfile(id: 'custom_$i', name: 'Custom $i', description: 'd'),
      ];

      await settings.setSubagentProfiles(profiles);

      expect(settings.subagentProfiles.length, lessThanOrEqualTo(20));
      expect(
        settings.subagentProfiles.any((p) => p.id == 'empty-name'),
        isFalse,
      );
      expect(
        settings.subagentProfiles.any((p) => p.id == 'bad budget'),
        isFalse,
      );
      expect(settings.subagentProfiles.any((p) => p.id == 'valid'), isTrue);
    });
  });
}
