import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/tts/network_tts.dart';

Future<SettingsProvider> _loadedSettings() async {
  final settings = SettingsProvider();
  for (var i = 0; i < 400 && !settings.isLoaded; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  expect(settings.isLoaded, isTrue);
  return settings;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'migrates old Gemini TTS rows in place and keeps custom fields',
    () async {
      final rows = <Map<String, dynamic>>[
        <String, dynamic>{
          'kind': 'gemini',
          'enabled': true,
          'name': 'Gemini old',
          'apiKey': 'g-key',
          'baseUrl': 'https://generativelanguage.googleapis.com/v1beta/',
          'model': 'gemini-3.1-flash-tts-preview',
          'voiceName': 'Kore',
          'customFlag': true,
          'nested': <String, dynamic>{'x': 1},
        },
        <String, dynamic>{
          'id': 'custom-id',
          'kind': 'gemini',
          'enabled': true,
          'name': 'Relay',
          'apiKey': 'r-key',
          'baseUrl': 'https://relay.example.com/v1beta',
          'model': 'gemini-2.5-pro-preview-tts',
          'voiceName': 'Puck',
          'customFlag': 'keep',
        },
        <String, dynamic>{
          'id': 'open-id',
          'kind': 'openai',
          'enabled': true,
          'name': 'OpenAI',
          'apiKey': 'o-key',
          'baseUrl': 'https://api.openai.com/v1',
          'model': 'gpt-4o-mini-tts',
          'voice': 'alloy',
          'customField': 'keep',
        },
      ];
      SharedPreferences.setMockInitialValues(<String, Object>{
        'tts_services_v1': jsonEncode(rows),
      });

      final settings = await _loadedSettings();

      expect(settings.ttsServices.length, 3);
      final migrated = settings.ttsServices[0] as GeminiTtsOptions;
      expect(migrated.model, GeminiTtsOptions.defaultModel);
      expect(migrated.id, isNotEmpty);
      final gateway = settings.ttsServices[1] as GeminiTtsOptions;
      expect(gateway.model, 'gemini-2.5-pro-preview-tts');
      expect(gateway.id, 'custom-id');
      expect(
        (settings.ttsServices[2] as OpenAiTtsOptions).model,
        'gpt-4o-mini-tts',
      );

      final prefs = await SharedPreferences.getInstance();
      final storedRaw = prefs.getString('tts_services_v1')!;
      final stored = (jsonDecode(storedRaw) as List).cast<Map>();
      expect(stored.length, 3);

      final row0 = stored[0];
      expect(row0['id'], migrated.id);
      expect(row0['model'], GeminiTtsOptions.defaultModel);
      expect(row0['customFlag'], true);
      expect(row0['nested'], <String, dynamic>{'x': 1});

      final row1 = stored[1];
      expect(row1['id'], 'custom-id');
      expect(row1['model'], 'gemini-2.5-pro-preview-tts');
      expect(row1['customFlag'], 'keep');

      final row2 = stored[2];
      expect(row2['id'], 'open-id');
      expect(row2['customField'], 'keep');

      // A second load sees normalized rows and writes nothing again.
      final second = await _loadedSettings();
      expect(second.ttsServices.length, 3);
      expect(prefs.getString('tts_services_v1'), storedRaw);
    },
  );
}
