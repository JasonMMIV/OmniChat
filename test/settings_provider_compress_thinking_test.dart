import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/providers/settings_provider.dart';

Future<SettingsProvider> _loadedProvider() async {
  final sp = SettingsProvider();
  final done = Completer<void>();
  void listener() {
    if (!done.isCompleted) done.complete();
  }

  sp.addListener(listener);
  await done.future.timeout(const Duration(seconds: 10));
  sp.removeListener(listener);
  return sp;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
  });

  test('compression thinking defaults to enabled', () async {
    final sp = await _loadedProvider();

    expect(sp.compressGenerationThinkingEnabled, isTrue);
    expect(sp.compressGenerationThinkingBudgetFor(32000), 32000);
  });

  test(
    'an explicitly disabled compression thinking setting stays disabled',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'compress_generation_thinking_enabled_v1': false,
      });
      final sp = await _loadedProvider();

      expect(sp.compressGenerationThinkingEnabled, isFalse);
      expect(sp.compressGenerationThinkingBudgetFor(32000), 0);
    },
  );

  test('reset compression thinking returns to enabled', () async {
    final sp = await _loadedProvider();
    await sp.setCompressGenerationThinkingEnabled(false);
    expect(sp.compressGenerationThinkingEnabled, isFalse);

    await sp.resetCompressGenerationThinkingEnabled();

    expect(sp.compressGenerationThinkingEnabled, isTrue);
    expect(sp.compressGenerationThinkingBudgetFor(32000), 32000);
  });
}
