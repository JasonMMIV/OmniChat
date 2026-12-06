import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/services/mcp/browser_use_environment.dart';
import 'package:OmniChat/core/services/mcp/chrome_devtools_mcp_spec.dart';

void main() {
  group('ChromeDevToolsMcpSpec (Phase 2 §3.2)', () {
    test('the package version is pinned, never @latest', () {
      expect(ChromeDevToolsMcpSpec.pinnedVersion, '1.15.0');
      expect(ChromeDevToolsMcpSpec.packageSpec, 'chrome-devtools-mcp@1.15.0');
      final args = ChromeDevToolsMcpSpec.buildMcpArgs();
      expect(args, contains('chrome-devtools-mcp@1.15.0'));
      expect(args.join(' '), isNot(contains('@latest')));
    });

    test('carries the verified headless/isolated flag set', () {
      final args = ChromeDevToolsMcpSpec.buildMcpArgs();
      for (final flag in <String>[
        '--headless',
        '--isolated',
        '--page-id-routing',
        '--idle-timeout',
        '15m',
        '--no-category-performance',
        '--no-category-memory',
        '--no-usage-statistics',
        '--no-performance-crux',
        '--screenshot-format',
        'jpeg',
        '--screenshot-max-width',
        '1280',
        '--screenshot-max-height',
        '960',
      ]) {
        expect(args, contains(flag), reason: 'missing $flag');
      }
    });

    test('only passes --executablePath when needed', () {
      const chrome = RenderBrowser(
        path: r'C:\Chrome\chrome.exe',
        label: 'Chrome',
      );
      const edge = RenderBrowser(
        path: r'C:\Edge\msedge.exe',
        label: 'Edge',
      );

      expect(
        ChromeDevToolsMcpSpec.buildMcpArgs(browser: chrome),
        isNot(contains('--executablePath')),
      );
      expect(
        ChromeDevToolsMcpSpec.buildMcpArgs(
          browser: chrome,
          useExplicitExecutablePath: true,
        ),
        contains('--executablePath'),
      );
      final edgeArgs = ChromeDevToolsMcpSpec.buildMcpArgs(browser: edge);
      expect(edgeArgs, contains('--executablePath'));
      expect(edgeArgs, contains(r'C:\Edge\msedge.exe'));
    });

    test('scrubs sensitive variables but keeps the OS runtime essentials', () {
      final env = ChromeDevToolsMcpSpec.buildScrubbedStdioEnvironment(
        sourceEnv: <String, String>{
          'SystemRoot': r'C:\Windows',
          'COMSPEC': r'C:\Windows\System32\cmd.exe',
          'PATH': r'C:\nodejs',
          'programfiles(x86)': r'C:\Program Files (x86)',
          'OPENAI_API_KEY': 'sk-secret',
          'HTTPS_PROXY': 'http://proxy',
          'AWS_SECRET_ACCESS_KEY': 'secret',
        },
      );
      expect(env['SystemRoot'], r'C:\Windows');
      expect(env['ComSpec'], r'C:\Windows\System32\cmd.exe');
      expect(env['PATH'], r'C:\nodejs');
      expect(env['ProgramFiles(x86)'], r'C:\Program Files (x86)');
      expect(env.containsKey('OPENAI_API_KEY'), isFalse);
      expect(env.containsKey('HTTPS_PROXY'), isFalse);
      expect(env.containsKey('AWS_SECRET_ACCESS_KEY'), isFalse);
      expect(env['NO_COLOR'], '1');
      expect(env['CI'], 'true');
      expect(env['LANG'], 'C.UTF-8');
      expect(env['CHROME_DEVTOOLS_MCP_NO_UPDATE_CHECKS'], '1');
    });

    test('wraps npx in cmd /c on Windows and calls npx directly elsewhere', () {
      final windows = ChromeDevToolsMcpSpec.buildLaunchSpec(
        isWindows: true,
        sourceEnv: const <String, String>{},
      );
      expect(windows.command, 'cmd');
      expect(windows.arguments.take(3).toList(), <String>[
        '/c',
        'npx',
        '-y',
      ]);

      final posix = ChromeDevToolsMcpSpec.buildLaunchSpec(
        isWindows: false,
        sourceEnv: const <String, String>{},
      );
      expect(posix.command, 'npx');
      expect(posix.arguments.first, '-y');
      expect(posix.arguments, isNot(contains('/c')));
    });

    test('cache key includes the conversation scope', () {
      final a = ChromeDevToolsMcpSpec.buildLaunchSpec(
        isWindows: false,
        sourceEnv: const <String, String>{},
        scopeKey: 'conversation-a',
      );
      final b = ChromeDevToolsMcpSpec.buildLaunchSpec(
        isWindows: false,
        sourceEnv: const <String, String>{},
        scopeKey: 'conversation-b',
      );
      expect(a.cacheKey, isNot(b.cacheKey));
      expect(
        a.cacheKey,
        ChromeDevToolsMcpSpec.buildLaunchSpec(
          isWindows: false,
          sourceEnv: const <String, String>{},
          scopeKey: 'conversation-a',
        ).cacheKey,
      );
    });

    test('cache key changes with the executable path', () {
      final base = ChromeDevToolsMcpSpec.buildLaunchSpec(
        isWindows: false,
        sourceEnv: const <String, String>{},
      );
      final withChrome = ChromeDevToolsMcpSpec.buildLaunchSpec(
        isWindows: false,
        sourceEnv: const <String, String>{},
        browser: const RenderBrowser(path: '/chrome', label: 'Chrome'),
        useExplicitExecutablePath: true,
      );
      expect(base.cacheKey, isNot(withChrome.cacheKey));
      expect(
        base.cacheKey,
        ChromeDevToolsMcpSpec.buildLaunchSpec(
          isWindows: false,
          sourceEnv: const <String, String>{},
        ).cacheKey,
      );
    });
  });
}
