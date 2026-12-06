import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/services/mcp/browser_use_environment.dart';

void main() {
  group('lookupEnvIgnoreCase (Phase 2 §3.1 C4)', () {
    test('matches keys regardless of case', () {
      final env = <String, String>{
        'PROGRAMFILES(X86)': r'C:\Program Files (x86)',
        'Path': r'C:\Windows',
      };
      expect(
        lookupEnvIgnoreCase(env, 'ProgramFiles(x86)'),
        r'C:\Program Files (x86)',
      );
      expect(lookupEnvIgnoreCase(env, 'PATH'), r'C:\Windows');
      expect(lookupEnvIgnoreCase(env, 'missing'), isNull);
    });
  });

  group('defaultBrowserCandidates', () {
    test('covers ProgramFiles, ProgramFiles(x86) and LocalAppData', () {
      final candidates = defaultBrowserCandidates(
        os: 'windows',
        env: <String, String>{
          'ProgramFiles': r'C:\Program Files',
          'PROGRAMFILES(X86)': r'C:\Program Files (x86)',
          'LOCALAPPDATA': r'C:\Users\me\AppData\Local',
        },
      );
      expect(
        candidates,
        contains(r'C:\Program Files (x86)\Google\Chrome\Application\chrome.exe'),
      );
      expect(
        candidates,
        contains(r'C:\Users\me\AppData\Local\Microsoft\Edge\Application\msedge.exe'),
      );
    });

    test('macOS includes Chrome, Chromium and Edge', () {
      final candidates = defaultBrowserCandidates(
        os: 'macos',
        env: const <String, String>{},
      );
      expect(
        candidates,
        contains('/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'),
      );
      expect(
        candidates,
        contains('/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge'),
      );
    });
  });

  group('browserLabelForPath', () {
    test('detects Edge on Windows and macOS', () {
      expect(browserLabelForPath(r'C:\Program Files\msedge.exe'), 'Edge');
      expect(
        browserLabelForPath(
          '/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge',
        ),
        'Edge',
      );
      expect(
        browserLabelForPath('/usr/bin/chromium-browser'),
        'Chromium',
      );
      expect(
        browserLabelForPath(
          '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
        ),
        'Chrome',
      );
    });
  });

  group('resolveLocalBrowserAsync', () {
    test('returns null on Android/iOS', () async {
      expect(
        await resolveLocalBrowserAsync(
          operatingSystem: 'android',
          env: const <String, String>{},
          fileExists: (_) async => true,
        ),
        isNull,
      );
    });

    test('uses the custom path first, with an async existence check', () async {
      final checked = <String>[];
      final browser = await resolveLocalBrowserAsync(
        customPath: r'D:\Browsers\chrome.exe',
        operatingSystem: 'windows',
        env: const <String, String>{},
        fileExists: (path) async {
          checked.add(path);
          return path == r'D:\Browsers\chrome.exe';
        },
      );
      expect(browser?.path, r'D:\Browsers\chrome.exe');
      expect(browser?.label, 'Chrome');
      expect(checked, contains(r'D:\Browsers\chrome.exe'));
    });

    test('falls through to an Edge-only Windows install', () async {
      final edge = r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe';
      final browser = await resolveLocalBrowserAsync(
        operatingSystem: 'windows',
        env: <String, String>{
          'ProgramFiles': r'C:\Program Files',
          'programfiles(x86)': r'C:\Program Files (x86)',
        },
        fileExists: (path) async => path == edge,
      );
      expect(browser?.path, edge);
      expect(browser?.label, 'Edge');
    });
  });

  group('resolveNpxAsync', () {
    test('finds npx.cmd on Windows PATH', () async {
      final found = await resolveNpxAsync(
        operatingSystem: 'windows',
        env: <String, String>{
          'PATH': r'C:\Windows;C:\Program Files\nodejs',
        },
        fileExists: (path) async =>
            path == r'C:\Program Files\nodejs\npx.cmd',
      );
      expect(found, r'C:\Program Files\nodejs\npx.cmd');
    });

    test('finds npx on a POSIX PATH', () async {
      final found = await resolveNpxAsync(
        operatingSystem: 'linux',
        env: const <String, String>{'PATH': '/usr/bin:/bin'},
        fileExists: (path) async => path == '/usr/bin/npx',
      );
      expect(found, '/usr/bin/npx');
    });
  });

  group('BrowserUseEnvironment.check', () {
    test('reports ready when both browser and npx exist', () async {
      final readiness = await BrowserUseEnvironment.check(
        operatingSystem: 'windows',
        env: <String, String>{
          'PATH': r'C:\nodejs',
          'ProgramFiles': r'C:\Program Files',
        },
        fileExists: (path) async =>
            path == r'C:\nodejs\npx.cmd' ||
            path == r'C:\Program Files\Google\Chrome\Application\chrome.exe',
      );
      expect(readiness.status, BrowserUseReadinessStatus.ready);
      expect(readiness.browser?.label, 'Chrome');
      expect(readiness.npxPath, r'C:\nodejs\npx.cmd');
      expect(readiness.isReady, isTrue);
    });

    test('classifies each missing piece', () async {
      final missingBoth = await BrowserUseEnvironment.check(
        operatingSystem: 'windows',
        env: <String, String>{'PATH': r'C:\empty'},
        fileExists: (_) async => false,
      );
      expect(missingBoth.status, BrowserUseReadinessStatus.missingBoth);

      final missingBrowser = await BrowserUseEnvironment.check(
        operatingSystem: 'linux',
        env: const <String, String>{'PATH': '/usr/bin'},
        fileExists: (path) async => path == '/usr/bin/npx',
      );
      expect(
        missingBrowser.status,
        BrowserUseReadinessStatus.missingBrowser,
      );

      final missingNode = await BrowserUseEnvironment.check(
        operatingSystem: 'linux',
        env: const <String, String>{'PATH': '/usr/bin'},
        fileExists: (path) async => path == '/usr/bin/google-chrome',
      );
      expect(missingNode.status, BrowserUseReadinessStatus.missingNode);
    });

    test('reports unsupportedPlatform on mobile', () async {
      final readiness = await BrowserUseEnvironment.check(
        operatingSystem: 'ios',
        env: const <String, String>{},
        fileExists: (_) async => true,
      );
      expect(
        readiness.status,
        BrowserUseReadinessStatus.unsupportedPlatform,
      );
      expect(readiness.diagnostic, isNotEmpty);
    });
  });
}
