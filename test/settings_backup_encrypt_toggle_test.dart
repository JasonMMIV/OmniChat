// SettingsProvider: backup settings encryption is an explicit opt-in toggle
// (key `backup_encrypt_settings_v1`). It must default to false so backups stay
// plaintext unless the user turns encryption on (manual §7.3).
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/providers/settings_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('backup encryption defaults to off and persists the toggle', (
    tester,
  ) async {
    final settings = SettingsProvider();
    addTearDown(settings.dispose);
    await tester.pumpAndSettle(const Duration(milliseconds: 50));

    expect(settings.backupEncryptSettings, isFalse);

    await settings.setBackupEncryptSettings(true);
    expect(settings.backupEncryptSettings, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('backup_encrypt_settings_v1'), isTrue);

    await settings.setBackupEncryptSettings(false);
    expect(settings.backupEncryptSettings, isFalse);
    expect(prefs.getBool('backup_encrypt_settings_v1'), isFalse);
  });

  testWidgets('loads a stored encryption toggle on start', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'backup_encrypt_settings_v1': true,
    });
    final settings = SettingsProvider();
    addTearDown(settings.dispose);
    await tester.pumpAndSettle(const Duration(milliseconds: 50));

    expect(settings.backupEncryptSettings, isTrue);
  });
}
