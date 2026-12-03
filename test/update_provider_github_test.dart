import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:OmniChat/core/providers/update_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Routes every request through a canned handler and counts the calls so
/// throttle behaviour can be observed.
class _FakeHttpClient extends http.BaseClient {
  _FakeHttpClient(this.handler);

  final http.Response Function(Uri url) handler;
  int callCount = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    callCount++;
    final response = handler(request.url);
    return http.StreamedResponse(
      Stream<List<int>>.value(response.bodyBytes),
      response.statusCode,
      contentLength: response.bodyBytes.length,
      headers: response.headers,
    );
  }
}

Map<String, Object> _apiRelease({String tag = 'v1.30.0'}) => {
      'tag_name': tag,
      'html_url': 'https://github.com/JasonMMIV/OmniChat/releases/tag/$tag',
      'body': '### Changed\n- Faster agent runs\n- Fixed updater',
      'published_at': '2026-12-01T08:00:00Z',
      'assets': [
        {
          'name': 'OmniChat_windows_${tag}_setup.exe',
          'browser_download_url':
              'https://github.com/JasonMMIV/OmniChat/releases/download/$tag/OmniChat_windows_${tag}_setup.exe',
        },
        {
          'name': 'OmniChat_${tag}_android.apk',
          'browser_download_url':
              'https://github.com/JasonMMIV/OmniChat/releases/download/$tag/OmniChat_${tag}_android.apk',
        },
        {
          'name': 'OmniChat_windows_${tag}_setup.exe.sha1',
          'browser_download_url':
              'https://github.com/JasonMMIV/OmniChat/releases/download/$tag/OmniChat_windows_${tag}_setup.exe.sha1',
        },
      ],
    };

String _atomFeed({String tag = 'v1.30.0'}) => '''<?xml version="1.0" encoding="UTF-8"?>
<feed xmlns="http://www.w3.org/2005/Atom">
  <entry>
    <id>tag:github.com,2008:Repository/1/$tag</id>
    <link rel="alternate" type="text/html" href="https://github.com/JasonMMIV/OmniChat/releases/tag/$tag"/>
    <title>OmniChat $tag</title>
  </entry>
</feed>
''';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  UpdateProvider providerWith(http.Client client) =>
      UpdateProvider(client: client)
        ..debugCurrentVersionOverride = '1.29.1';

  test('UpdateRelease.fromGitHubJson selects platform assets by name', () {
    final release = UpdateRelease.fromGitHubJson(_apiRelease());
    expect(release.tagName, 'v1.30.0');
    expect(release.version, '1.30.0');
    expect(release.notes, contains('Faster agent runs'));
    expect(release.publishedAt, isNotNull);
    expect(
      release.windowsSetupUrl,
      'https://github.com/JasonMMIV/OmniChat/releases/download/v1.30.0/OmniChat_windows_v1.30.0_setup.exe',
    );
    expect(
      release.androidApkUrl,
      'https://github.com/JasonMMIV/OmniChat/releases/download/v1.30.0/OmniChat_v1.30.0_android.apk',
    );
    expect(
      release.releaseUrl,
      'https://github.com/JasonMMIV/OmniChat/releases/tag/v1.30.0',
    );
  });

  test('isNewer compares numeric segments and tolerates the v prefix', () {
    expect(UpdateRelease.isNewer('1.30.0', '1.29.1'), isTrue);
    expect(UpdateRelease.isNewer('v1.30.0', '1.29.1'), isTrue);
    expect(UpdateRelease.isNewer('1.29.1', '1.29.1'), isFalse);
    expect(UpdateRelease.isNewer('1.29.0', '1.29.1'), isFalse);
    expect(UpdateRelease.isNewer('2.0', '1.9.9'), isTrue);
  });

  test('fromTagName builds the release page fallback without asset URLs', () {
    final release = UpdateRelease.fromTagName(
      'v1.31.0',
      'https://github.com/JasonMMIV/OmniChat/releases/tag/v1.31.0',
    );
    expect(release.version, '1.31.0');
    expect(release.notes, isEmpty);
    expect(release.windowsSetupUrl, isNull);
    expect(release.androidApkUrl, isNull);
  });

  test(
      'checkForUpdates stores a newer release and persists the throttle timestamp',
      () async {
    final client = _FakeHttpClient(
      (url) => http.Response(jsonEncode(_apiRelease()), 200),
    );
    final provider = providerWith(client);
    await provider.checkForUpdates();
    expect(provider.available?.version, '1.30.0');
    expect(provider.error, isNull);
    expect(provider.checkError, isNull);
    expect(provider.lastCheckedAt, isNotNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt(kUpdateLastCheckPref), greaterThan(0));
  });

  test('checkForUpdates clears availability when the running build is current',
      () async {
    final client = _FakeHttpClient(
      (url) => http.Response(jsonEncode(_apiRelease(tag: 'v1.29.1')), 200),
    );
    final provider = providerWith(client);
    await provider.checkForUpdates();
    expect(provider.available, isNull);
    expect(provider.error, isNull);
  });

  test('falls back to the Atom feed when the API is rate-limited', () async {
    final client = _FakeHttpClient((url) {
      if (url.host == 'api.github.com') {
        return http.Response('rate limited', 403);
      }
      return http.Response(
        _atomFeed(),
        200,
        headers: {'content-type': 'application/atom+xml'},
      );
    });
    final provider = providerWith(client);
    await provider.checkForUpdates();
    expect(provider.available?.version, '1.30.0');
    // The Atom feed carries no asset list — the UI falls back to the page URL.
    expect(provider.available?.windowsSetupUrl, isNull);
    expect(provider.available?.androidApkUrl, isNull);
    expect(
      provider.available?.releaseUrl,
      'https://github.com/JasonMMIV/OmniChat/releases/tag/v1.30.0',
    );
  });

  test('Atom fallback tolerates tags without a v prefix', () async {
    final client = _FakeHttpClient((url) {
      if (url.host == 'api.github.com') {
        return http.Response('rate limited', 429);
      }
      return http.Response(_atomFeed(tag: '1.30.0'), 200);
    });
    final provider = providerWith(client);
    await provider.checkForUpdates();
    expect(provider.available?.version, '1.30.0');
    expect(provider.checkError, isNull);
  });

  test('records an error when both sources fail', () async {
    final client = _FakeHttpClient((url) => http.Response('nope', 500));
    final provider = providerWith(client);
    await provider.checkForUpdates();
    expect(provider.available, isNull);
    expect(provider.checkError, isNotNull);
    expect(provider.error, isNull);
  });

  test('automatic checks are throttled; force bypasses the throttle', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kUpdateLastCheckPref: DateTime.now().millisecondsSinceEpoch,
    });
    final client = _FakeHttpClient(
      (url) => http.Response(jsonEncode(_apiRelease()), 200),
    );
    final provider = UpdateProvider(client: client)
      ..debugCurrentVersionOverride = '1.29.1';
    await provider.checkForUpdates();
    expect(client.callCount, 0);
    await provider.checkForUpdates(force: true);
    expect(client.callCount, 1);
    expect(provider.available?.version, '1.30.0');
  });
}
