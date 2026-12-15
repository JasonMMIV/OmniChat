// SettingsProvider: the image generation model is an independent selection
// (key `image_model_v1`) with no fallback. Deleting the provider/model must not
// leave a dangling choice.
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

  testWidgets('set and reset persist image_model_v1', (tester) async {
    final settings = SettingsProvider();
    addTearDown(settings.dispose);
    await tester.pumpAndSettle(const Duration(milliseconds: 50));

    expect(settings.imageModelKey, isNull);

    await settings.setImageModel('openai', 'gpt-image-1');
    expect(settings.imageModelKey, 'openai::gpt-image-1');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('image_model_v1'), 'openai::gpt-image-1');

    await settings.resetImageModel();
    expect(settings.imageModelKey, isNull);
    expect(prefs.getString('image_model_v1'), isNull);
  });

  testWidgets('loads a stored selection on start', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'image_model_v1': 'myprovider::my-image-model',
    });
    final settings = SettingsProvider();
    addTearDown(settings.dispose);
    await tester.pumpAndSettle(const Duration(milliseconds: 50));

    expect(settings.imageModelProvider, 'myprovider');
    expect(settings.imageModelId, 'my-image-model');
  });

  testWidgets('copyWith keeps the image model', (tester) async {
    final settings = SettingsProvider();
    addTearDown(settings.dispose);
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    await settings.setImageModel('openai', 'gpt-image-1');

    final copy = settings.copyWith();
    addTearDown(copy.dispose);
    expect(copy.imageModelKey, 'openai::gpt-image-1');
  });

  testWidgets('deleting the provider clears the image model', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'image_model_v1': 'gone::gpt-image-1',
      'provider_configs_v1': '{}',
    });
    final settings = SettingsProvider();
    addTearDown(settings.dispose);
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    expect(settings.imageModelKey, 'gone::gpt-image-1');

    await settings.clearSelectionsForProvider('gone');
    expect(settings.imageModelKey, isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('image_model_v1'), isNull);
  });

  testWidgets('deleting the model clears the image model', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'image_model_v1': 'openai::gpt-image-1',
    });
    final settings = SettingsProvider();
    addTearDown(settings.dispose);
    await tester.pumpAndSettle(const Duration(milliseconds: 50));

    await settings.clearSelectionsForModel('openai', 'gpt-image-1');
    expect(settings.imageModelKey, isNull);
  });
}
