// Phase 2 (docs/headless_browser_and_browser_use_plan.md §3.1): self-contained,
// fully asynchronous desktop environment detection for the built-in
// `browser_use` subagent.
//
// Nothing here touches Flutter: the readiness probe only needs dart:io and can
// be exercised with injected env / platform / file-existence seams. Every
// filesystem check is async (`File.exists`, never `existsSync`) so the UI
// isolate is never blocked by a slow network drive.
library;

import 'dart:io';

class RenderBrowser {
  const RenderBrowser({required this.path, required this.label});

  final String path;

  /// `Chrome` | `Edge` | `Chromium`. `chrome-devtools-mcp` officially supports
  /// Chrome; Edge/Chromium work but may need `--executablePath`.
  final String label;

  @override
  String toString() => '$label ($path)';
}

enum BrowserUseReadinessStatus {
  ready,
  unsupportedPlatform,
  missingBrowser,
  missingNode,
  missingBoth,
}

class BrowserUseReadiness {
  const BrowserUseReadiness({
    required this.status,
    this.browser,
    this.npxPath,
    this.checkedAt,
  });

  final BrowserUseReadinessStatus status;
  final RenderBrowser? browser;
  final String? npxPath;
  final DateTime? checkedAt;

  bool get isReady => status == BrowserUseReadinessStatus.ready;

  /// Plain-English repair guidance used in `subagent_unavailable` results and
  /// the settings card. Kept dependency-free so it is testable.
  String get diagnostic {
    switch (status) {
      case BrowserUseReadinessStatus.ready:
        return 'Ready: ${browser?.label ?? 'Chrome'} detected.';
      case BrowserUseReadinessStatus.unsupportedPlatform:
        return 'Browser Use is only available on Windows, macOS and Linux.';
      case BrowserUseReadinessStatus.missingBrowser:
        return 'No Chrome/Chromium/Edge installation was found. Install Google '
            'Chrome, or set a custom browser executable path in Settings → '
            'Subagent profiles.';
      case BrowserUseReadinessStatus.missingNode:
        return 'Node.js 20+ with npx was not found on PATH. Install Node.js, '
            'then retry.';
      case BrowserUseReadinessStatus.missingBoth:
        return 'Neither a Chrome/Chromium/Edge browser nor Node.js 20+ (npx) '
            'was found. Install both, then retry.';
    }
  }
}

/// Case-insensitive environment lookup.
///
/// Windows exposes `ProgramFiles(x86)` with inconsistent casing depending on
/// the caller (`PROGRAMFILES(X86)` in some shells). A plain map lookup
/// therefore missed Edge on machines that only have Edge installed.
String? lookupEnvIgnoreCase(Map<String, String> env, String key) {
  final direct = env[key];
  if (direct != null) return direct;
  final lowered = key.toLowerCase();
  for (final entry in env.entries) {
    if (entry.key.toLowerCase() == lowered) return entry.value;
  }
  return null;
}

bool _isDesktopOs(String operatingSystem) =>
    operatingSystem == 'windows' ||
    operatingSystem == 'macos' ||
    operatingSystem == 'linux';

/// Classify a browser executable path into the three supported labels.
String browserLabelForPath(String path) {
  final lower = path.toLowerCase();
  if (lower.contains('msedge') ||
      lower.contains('microsoft edge') ||
      lower.contains('microsoft-edge')) {
    return 'Edge';
  }
  if (lower.contains('chromium')) return 'Chromium';
  return 'Chrome';
}

/// Resolve the browser executable to drive.
///
/// Priority: [customPath] → `OMNICHAT_BROWSER_CHROME_PATH` → platform default
/// candidates. Returns null on mobile (there is no desktop Chrome to drive)
/// or when nothing exists.
Future<RenderBrowser?> resolveLocalBrowserAsync({
  String? customPath,
  Map<String, String>? env,
  String? operatingSystem,
  Future<bool> Function(String path)? fileExists,
}) async {
  final sourceEnv = env ?? Platform.environment;
  final os = operatingSystem ?? Platform.operatingSystem;
  final exists = fileExists ?? (String p) => File(p).exists();
  if (!_isDesktopOs(os)) return null;

  Future<RenderBrowser?> probe(String? raw) async {
    final candidate = (raw ?? '').trim();
    if (candidate.isEmpty) return null;
    if (!await exists(candidate)) return null;
    return RenderBrowser(
      path: candidate,
      label: browserLabelForPath(candidate),
    );
  }

  final explicit = await probe(customPath);
  if (explicit != null) return explicit;

  final fromEnv = await probe(
    lookupEnvIgnoreCase(sourceEnv, 'OMNICHAT_BROWSER_CHROME_PATH'),
  );
  if (fromEnv != null) return fromEnv;

  for (final candidate in defaultBrowserCandidates(os: os, env: sourceEnv)) {
    final found = await probe(candidate);
    if (found != null) return found;
  }
  return null;
}

/// Platform default candidate paths, in priority order (Chrome before
/// Edge/Chromium). Pure so the ordering is testable.
List<String> defaultBrowserCandidates({
  required String os,
  required Map<String, String> env,
}) {
  String envPath(String key) => lookupEnvIgnoreCase(env, key) ?? '';

  if (os == 'windows') {
    final programFiles = envPath('ProgramFiles');
    final programFilesX86 = envPath('ProgramFiles(x86)');
    final localAppData = envPath('LocalAppData');
    final out = <String>[];
    for (final root in <String>[programFiles, programFilesX86, localAppData]) {
      if (root.trim().isEmpty) continue;
      out.add('$root\\Google\\Chrome\\Application\\chrome.exe');
    }
    for (final root in <String>[programFiles, programFilesX86, localAppData]) {
      if (root.trim().isEmpty) continue;
      out.add('$root\\Microsoft\\Edge\\Application\\msedge.exe');
    }
    return out;
  }

  if (os == 'macos') {
    return const <String>[
      '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
      '/Applications/Chromium.app/Contents/MacOS/Chromium',
      '/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge',
    ];
  }

  return const <String>[
    '/usr/bin/google-chrome',
    '/usr/bin/google-chrome-stable',
    '/usr/bin/chromium',
    '/usr/bin/chromium-browser',
    '/usr/bin/microsoft-edge',
    '/opt/google/chrome/chrome',
  ];
}

/// Resolve `npx` from PATH (Windows also checks `.cmd`/`.exe` shims).
Future<String?> resolveNpxAsync({
  Map<String, String>? env,
  String? operatingSystem,
  Future<bool> Function(String path)? fileExists,
}) async {
  final sourceEnv = env ?? Platform.environment;
  final os = operatingSystem ?? Platform.operatingSystem;
  final exists = fileExists ?? (String p) => File(p).exists();
  final pathVar = lookupEnvIgnoreCase(sourceEnv, 'PATH') ?? '';
  final separator = os == 'windows' ? ';' : ':';
  final names = os == 'windows'
      ? const <String>['npx.cmd', 'npx.exe', 'npx.bat', 'npx']
      : const <String>['npx'];
  for (final rawDir in pathVar.split(separator)) {
    final dir = rawDir.trim();
    if (dir.isEmpty) continue;
    for (final name in names) {
      final candidate = os == 'windows' ? '$dir\\$name' : '$dir/$name';
      if (await exists(candidate)) return candidate;
    }
  }
  return null;
}

/// Process-wide, single-flight readiness probe for the settings card and the
/// subagent launch path. The result is cached for the process lifetime; a
/// custom path change or an explicit refresh invalidates it.
abstract final class BrowserUseEnvironment {
  BrowserUseEnvironment._();

  static BrowserUseReadiness? _cached;
  static String? _cachedCustomPath;
  static Future<BrowserUseReadiness>? _inflight;
  static String? _inflightCustomPath;

  static Future<BrowserUseReadiness> check({
    String? customBrowserPath,
    bool forceRefresh = false,
    // Test seams: any of these bypasses the process cache.
    Map<String, String>? env,
    String? operatingSystem,
    Future<bool> Function(String path)? fileExists,
  }) {
    final custom = (customBrowserPath ?? '').trim();
    final seamInjected =
        env != null || operatingSystem != null || fileExists != null;
    if (seamInjected) {
      return _compute(
        custom: custom,
        env: env,
        operatingSystem: operatingSystem,
        fileExists: fileExists,
      );
    }

    if (!forceRefresh && _cached != null && _cachedCustomPath == custom) {
      return Future<BrowserUseReadiness>.value(_cached);
    }
    final inflight = _inflight;
    if (!forceRefresh && inflight != null && _inflightCustomPath == custom) {
      return inflight;
    }

    late final Future<BrowserUseReadiness> future;
    future = _compute(custom: custom)
        .then((value) {
          _cached = value;
          _cachedCustomPath = custom;
          return value;
        })
        .whenComplete(() {
          if (identical(_inflight, future)) _inflight = null;
        });
    _inflight = future;
    _inflightCustomPath = custom;
    return future;
  }

  static Future<BrowserUseReadiness> _compute({
    required String custom,
    Map<String, String>? env,
    String? operatingSystem,
    Future<bool> Function(String path)? fileExists,
  }) async {
    final os = operatingSystem ?? Platform.operatingSystem;
    final checkedAt = DateTime.now();
    if (!_isDesktopOs(os)) {
      return BrowserUseReadiness(
        status: BrowserUseReadinessStatus.unsupportedPlatform,
        checkedAt: checkedAt,
      );
    }

    RenderBrowser? browser;
    String? npxPath;
    try {
      browser = await resolveLocalBrowserAsync(
        customPath: custom,
        env: env,
        operatingSystem: os,
        fileExists: fileExists,
      );
    } catch (_) {
      browser = null;
    }
    try {
      npxPath = await resolveNpxAsync(
        env: env,
        operatingSystem: os,
        fileExists: fileExists,
      );
    } catch (_) {
      npxPath = null;
    }

    final status = switch ((browser != null, npxPath != null)) {
      (true, true) => BrowserUseReadinessStatus.ready,
      (false, true) => BrowserUseReadinessStatus.missingBrowser,
      (true, false) => BrowserUseReadinessStatus.missingNode,
      (false, false) => BrowserUseReadinessStatus.missingBoth,
    };
    return BrowserUseReadiness(
      status: status,
      browser: browser,
      npxPath: npxPath,
      checkedAt: checkedAt,
    );
  }

  /// Drop the cached probe. Called when the user edits the custom browser
  /// path; also used by tests.
  static void invalidateCache() {
    _cached = null;
    _cachedCustomPath = null;
    _inflight = null;
    _inflightCustomPath = null;
  }

  /// Backwards-compatible alias used by tests.
  static void resetCacheForTesting() => invalidateCache();
}
