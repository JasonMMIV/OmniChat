import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/models/provider_oauth.dart';
import 'package:OmniChat/core/services/auth/codex_client_version.dart';

http.Client _clientWith(
  http.Response Function() respond, {
  void Function(http.Request request)? onRequest,
}) {
  return MockClient((request) async {
    onRequest?.call(request);
    return respond();
  });
}

http.Response _versionResponse(String version) => http.Response(
  jsonEncode(<String, dynamic>{'version': version}),
  200,
  headers: const <String, String>{'content-type': 'application/json'},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('returns the floor version when no cache or network exists', () async {
    final version = CodexClientVersion(
      clientFactory: () => MockClient((_) async => http.Response('', 500)),
    );
    expect(await version.current(), ProviderOAuthConstants.codexClientVersion);
    expect(ProviderOAuthConstants.codexClientVersion, '0.169.0');
  });

  test('accepts a newer stable version and bumps revision', () async {
    var notified = 0;
    http.Request? seen;
    final version = CodexClientVersion(
      clientFactory: () => _clientWith(
        () => _versionResponse('0.170.0'),
        onRequest: (request) => seen = request,
      ),
    )..addListener(() => notified += 1);

    await version.refresh();

    expect(version.version, '0.170.0');
    expect(version.revision, 1);
    expect(notified, 1);
    expect(
      seen!.url.toString(),
      'https://registry.npmjs.org/@openai/codex/latest',
    );
    expect(seen!.headers['Accept'], 'application/json');
    expect(seen!.followRedirects, isFalse);

    // A later refresh with the same version does not bump the revision.
    await version.refresh(force: true);
    expect(version.revision, 1);
  });

  test('rejects downgrades, pre-releases and malformed versions', () async {
    var responseVersion = '0.171.0';
    final version = CodexClientVersion(
      clientFactory: () => _clientWith(() => _versionResponse(responseVersion)),
    );
    await version.refresh();
    expect(version.version, '0.171.0');

    for (final candidate in const [
      '0.170.0',
      '0.169.0',
      '0.172.0-beta.1',
      'v0.172.0',
      '0.172',
      'banana',
    ]) {
      responseVersion = candidate;
      await version.refresh(force: true);
      expect(version.version, '0.171.0', reason: candidate);
      expect(version.revision, 1, reason: candidate);
    }
  });

  test('rejects a cached version below the floor', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      codexClientVersionPrefsKey: jsonEncode(<String, dynamic>{
        'version': '0.160.0',
        'checkedAt': DateTime.now().millisecondsSinceEpoch,
      }),
    });
    final version = CodexClientVersion(
      clientFactory: () => MockClient((_) async => http.Response('', 500)),
    );
    expect(await version.current(), '0.169.0');
  });

  test('writes the accepted version to cache and loads it later', () async {
    final fixedNow = DateTime.fromMillisecondsSinceEpoch(1700000000000);
    final version = CodexClientVersion(
      clientFactory: () => _clientWith(() => _versionResponse('0.172.0')),
      now: () => fixedNow,
    );
    await version.refresh();

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(codexClientVersionPrefsKey);
    expect(raw, isNotNull);
    final decoded = jsonDecode(raw!) as Map<String, dynamic>;
    expect(decoded['version'], '0.172.0');
    expect(decoded['checkedAt'], fixedNow.millisecondsSinceEpoch);

    final restored = CodexClientVersion(
      clientFactory: () => MockClient((_) async => http.Response('', 500)),
      now: () => fixedNow.add(const Duration(hours: 1)),
    );
    expect(await restored.current(), '0.172.0');
  });

  test('corrupt cache falls back to the floor without throwing', () async {
    for (final raw in const ['{not json', '[]', '{"version":"nope"}']) {
      SharedPreferences.setMockInitialValues(<String, Object>{
        codexClientVersionPrefsKey: raw,
      });
      final version = CodexClientVersion(
        clientFactory: () => MockClient((_) async => http.Response('', 500)),
      );
      expect(await version.current(), '0.169.0', reason: raw);
    }
  });

  test(
    'throttles refreshes for six hours and retries failures in five minutes',
    () async {
      var now = DateTime.fromMillisecondsSinceEpoch(1700000000000);
      var calls = 0;
      var fail = true;
      final version = CodexClientVersion(
        clientFactory: () => MockClient((_) async {
          calls += 1;
          if (fail) return http.Response('', 503);
          return _versionResponse('0.170.0');
        }),
        now: () => now,
      );

      await version.refresh();
      expect(calls, 1);
      expect(version.version, '0.169.0');

      // Failure: 5-minute retry gate.
      now = now.add(const Duration(minutes: 4));
      await version.refresh();
      expect(calls, 1);
      now = now.add(const Duration(minutes: 1));
      fail = false;
      await version.refresh();
      expect(calls, 2);
      expect(version.version, '0.170.0');

      // Success: 6-hour refresh gate.
      now = now.add(const Duration(hours: 5));
      await version.refresh();
      expect(calls, 2);
      now = now.add(const Duration(hours: 1));
      await version.refresh();
      expect(calls, 3);
      expect(version.version, '0.170.0');
    },
  );

  test('concurrent refreshes share a single request', () async {
    final gate = Completer<void>();
    var calls = 0;
    final version = CodexClientVersion(
      clientFactory: () => MockClient((_) async {
        calls += 1;
        await gate.future;
        return _versionResponse('0.170.0');
      }),
    );

    final first = version.refresh();
    final second = version.refresh();
    final third = version.refresh(force: true);
    await Future<void>.delayed(Duration.zero);
    gate.complete();
    await Future.wait(<Future<void>>[first, second, third]);

    expect(calls, 1);
    expect(version.version, '0.170.0');
  });

  test('network errors are silent and keep the floor', () async {
    final version = CodexClientVersion(
      clientFactory: () => MockClient((_) async {
        throw http.ClientException('offline');
      }),
    );
    await version.refresh();
    expect(version.version, '0.169.0');
    expect(await version.current(), '0.169.0');
  });
}
