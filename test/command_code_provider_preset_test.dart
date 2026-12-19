import 'package:flutter_test/flutter_test.dart';
import 'package:OmniChat/core/providers/model_provider.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';

void main() {
  group('Command Code provider preset', () {
    test('uses the Provider API base URL and OpenAI transport', () {
      final cfg = ProviderConfig.defaultsFor('Command Code');
      expect(cfg.baseUrl, 'https://api.commandcode.ai/provider/v1');
      expect(cfg.providerType, ProviderKind.openai);
      expect(cfg.chatPath, '/chat/completions');
      expect(cfg.useResponseApi, isFalse);
      expect(cfg.enabled, isFalse);
    });

    test('hyphenated and lowercase keys still resolve to Command Code', () {
      for (final key in const [
        'command-code',
        'command_code',
        'CommandCode',
        'command code',
      ]) {
        expect(
          ProviderConfig.defaultsFor(key).baseUrl,
          'https://api.commandcode.ai/provider/v1',
        );
      }
    });

    test('balance is explicitly disabled and has no endpoint', () {
      final cfg = ProviderConfig.defaultsFor('Command Code');
      expect(cfg.balanceEnabled, isFalse);
      expect(cfg.balanceApiPath, isEmpty);
      expect(cfg.balanceResultKey, isEmpty);
    });

    test('getBalance is a no-op without a configured endpoint', () async {
      final cfg = ProviderConfig.defaultsFor('Command Code');
      expect(await ProviderManager.getBalance(cfg), '');
    });

    test(
      'a custom name that merely mentions Command Code keeps its own defaults',
      () {
        final cfg = ProviderConfig.defaultsFor('Command Code Proxy');
        expect(cfg.baseUrl, isNot('https://api.commandcode.ai/provider/v1'));
        expect(cfg.balanceApiPath, '/user/info');
        expect(cfg.balanceResultKey, 'data.available_balance');
      },
    );
  });
}
