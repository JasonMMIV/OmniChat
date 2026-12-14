// Phase 2 (docs/headless_browser_and_browser_use_plan.md §3.2): pinned launch
// specification for `chrome-devtools-mcp`.
//
// Rules:
//  * the package version is PINNED (never `@latest`) so a background npm
//    release cannot change the tool contract mid-run;
//  * the child environment is scrubbed to an OS white-list — no API keys,
//    proxies or user variables leak into a third-party MCP server;
//  * Windows goes through `cmd /c npx` because `npx` is a `.cmd` shim that
//    Process.start cannot execute directly.
//
// Proxy note: `HTTP_PROXY`/`HTTPS_PROXY` are deliberately NOT inherited — the
// value can embed credentials and the whole point is environment isolation.
// On a corporate proxy network, configure npm's proxy in `~/.npmrc` instead
// (`HOME`/`USERPROFILE` is inherited) or pre-cache the package once
// (`npx -y chrome-devtools-mcp@1.15.0 --help`) before using `browser_use`.
//
// Pure functions only: the platform flag is injectable, so the argv/env/cache
// key contracts are unit-testable without spawning anything.
library;

import 'dart:io';

import 'browser_use_environment.dart';

abstract final class ChromeDevToolsMcpSpec {
  ChromeDevToolsMcpSpec._();

  static const String serverName = 'Chrome DevTools';

  /// npm package name (no version).
  static const String npmPackage = 'chrome-devtools-mcp';

  /// Pinned version verified against `npx -y chrome-devtools-mcp@1.15.0
  /// --help` on 2026-12-06 (D7 gate). Bump deliberately, re-run `--help`,
  /// then update `chrome_devtools_mcp_spec_test.dart`.
  static const String pinnedVersion = '1.15.0';

  /// `name@version` passed to npx.
  static const String packageSpec = '$npmPackage@$pinnedVersion';

  /// Prefix every scoped tool is advertised under. Keeps the helper's tool
  /// names disjoint from global MCP servers and lets `permits()` allow only
  /// this family without an explicit allowlist.
  static const String toolPrefix = 'chrome_devtools__';

  /// Flags confirmed on 1.15.0. `--no-category-memory` also removes the
  /// heap-snapshot family (14 tools the helper never needs).
  static List<String> buildMcpArgs({
    RenderBrowser? browser,
    bool useExplicitExecutablePath = false,
  }) => <String>[
    '-y',
    packageSpec,
    '--headless',
    '--isolated',
    '--page-id-routing',
    '--viewport',
    '1280x720',
    '--screenshot-format',
    'jpeg',
    '--screenshot-quality',
    '75',
    '--screenshot-max-width',
    '1280',
    '--screenshot-max-height',
    '960',
    '--idle-timeout',
    '15m',
    '--no-category-performance',
    '--no-category-memory',
    '--no-usage-statistics',
    '--no-performance-crux',
    if (browser != null &&
        (useExplicitExecutablePath || browser.label != 'Chrome')) ...<String>[
      '--executablePath',
      browser.path,
    ],
  ];

  /// Environment variables copied from the parent process. Everything else is
  /// dropped (`includeParentEnvironment: false` at spawn time).
  static const List<String> inheritedEnvKeys = <String>[
    'SystemRoot',
    'ComSpec',
    'TEMP',
    'TMP',
    'PATH',
    'PATHEXT',
    'SystemDrive',
    'WINDIR',
    'USERPROFILE',
    'LOCALAPPDATA',
    'APPDATA',
    'ProgramFiles',
    'ProgramFiles(x86)',
    'HOME',
    'SHELL',
    'XDG_CONFIG_HOME',
    'XDG_CACHE_HOME',
  ];

  /// Forced values: no ANSI colours (MOCHA output parses cleaner), CI mode
  /// also disables usage statistics, a fixed locale, and no npm update checks
  /// (they add startup latency and network noise).
  static const Map<String, String> forcedEnv = <String, String>{
    'NO_COLOR': '1',
    'CI': 'true',
    'LANG': 'C.UTF-8',
    'CHROME_DEVTOOLS_MCP_NO_UPDATE_CHECKS': '1',
  };

  static Map<String, String> buildScrubbedStdioEnvironment({
    Map<String, String>? sourceEnv,
  }) {
    final source = sourceEnv ?? Platform.environment;
    final out = <String, String>{};
    for (final key in inheritedEnvKeys) {
      final value = lookupEnvIgnoreCase(source, key);
      if (value != null && value.isNotEmpty) out[key] = value;
    }
    out.addAll(forcedEnv);
    return out;
  }

  /// Resolve the complete launch triple. [isWindows] is injectable so the
  /// `cmd /c` wrapper can be asserted on any host.
  static ScopedMcpLaunchSpec buildLaunchSpec({
    bool? isWindows,
    RenderBrowser? browser,
    bool useExplicitExecutablePath = false,
    Map<String, String>? sourceEnv,
    String scopeKey = '',
  }) {
    final win = isWindows ?? Platform.isWindows;
    final args = buildMcpArgs(
      browser: browser,
      useExplicitExecutablePath: useExplicitExecutablePath,
    );
    final environment = buildScrubbedStdioEnvironment(sourceEnv: sourceEnv);
    return ScopedMcpLaunchSpec(
      command: win ? 'cmd' : 'npx',
      arguments: win ? <String>['/c', 'npx', ...args] : args,
      environment: environment,
      browser: browser,
      useExplicitExecutablePath: useExplicitExecutablePath,
      scopeKey: scopeKey,
    );
  }

  /// Stable cache identity: scope (conversation) + command + argv + browser
  /// path. The scope keeps two conversations from sharing one Chrome: one
  /// Stop/release must never kill another conversation's live browser.
  static String cacheKeyFor(ScopedMcpLaunchSpec spec) {
    final browserPath = spec.browser?.path ?? '';
    return '${spec.scopeKey}\u0000${spec.command}'
        '\u0000${spec.arguments.join('\u0000')}\u0000$browserPath';
  }
}

/// One fully-resolved scoped MCP launch description.
class ScopedMcpLaunchSpec {
  const ScopedMcpLaunchSpec({
    required this.command,
    required this.arguments,
    required this.environment,
    this.workingDirectory,
    this.browser,
    this.useExplicitExecutablePath = false,
    this.scopeKey = '',
  });

  final String command;
  final List<String> arguments;
  final Map<String, String> environment;
  final String? workingDirectory;
  final RenderBrowser? browser;
  final bool useExplicitExecutablePath;

  /// Conversation/workspace identity. Two scopes never share a pooled
  /// session. Empty = a shared pool entry (the MCP edit-sheet preset never
  /// uses the pool); the `browser_use` handler always passes a non-empty
  /// conversation/message key.
  final String scopeKey;

  String get cacheKey => ChromeDevToolsMcpSpec.cacheKeyFor(this);
}
