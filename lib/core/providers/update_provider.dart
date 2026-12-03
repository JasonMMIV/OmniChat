import 'dart:convert';
import 'dart:io' show File, Platform, Process, ProcessStartMode, exit;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:xml/xml.dart';

/// GitHub repository that publishes OmniChat releases. GitHub Releases is the
/// single source of truth for update checks — no separately maintained update
/// manifest exists (the Anybuff approach).
const String kUpdateGithubRepo = 'JasonMMIV/OmniChat';
const String kUpdateReleasesPageUrl =
    'https://github.com/$kUpdateGithubRepo/releases/latest';
const String kUpdateReleasesApiUrl =
    'https://api.github.com/repos/$kUpdateGithubRepo/releases/latest';
const String kUpdateReleasesAtomUrl =
    'https://github.com/$kUpdateGithubRepo/releases.atom';

/// Minimum interval between automatic (startup) update checks. Manual checks
/// (`force: true`) bypass the throttle so GitHub's unauthenticated API rate
/// limit (60 req/h per IP) is never hammered.
const Duration kUpdateAutoCheckThrottle = Duration(hours: 4);
const String kUpdateLastCheckPref = 'app_update_last_check_ms_v1';

/// A GitHub release relevant to update checks.
class UpdateRelease {
  final String tagName; // e.g. 'v1.30.0'
  final String version; // tagName without the leading 'v'
  final String releaseUrl; // GitHub release page (opens in the browser)
  final String notes; // markdown body from the release (may be empty)
  final DateTime? publishedAt;
  final String? windowsSetupUrl; // OmniChat_windows_*_setup.exe asset
  final String? androidApkUrl; // OmniChat_*_android.apk asset

  const UpdateRelease({
    required this.tagName,
    required this.version,
    required this.releaseUrl,
    this.notes = '',
    this.publishedAt,
    this.windowsSetupUrl,
    this.androidApkUrl,
  });

  /// Parses a GitHub `releases/latest` API payload. Platform assets are
  /// matched by the release naming convention:
  /// `OmniChat_windows_<tag>_setup.exe` and `OmniChat_<tag>_android.apk`.
  factory UpdateRelease.fromGitHubJson(Map<String, dynamic> json) {
    final tag = (json['tag_name'] ?? '').toString().trim();
    final version = tag.replaceFirst(RegExp('^v', caseSensitive: false), '');
    String? windowsSetupUrl;
    String? androidApkUrl;
    final assets = (json['assets'] as List?) ?? const [];
    for (final asset in assets) {
      if (asset is! Map) continue;
      final name = (asset['name'] ?? '').toString().toLowerCase();
      final url = (asset['browser_download_url'] ?? '').toString();
      if (url.isEmpty) continue;
      if (name.contains('omnichat') &&
          name.contains('_setup') &&
          name.endsWith('.exe')) {
        windowsSetupUrl ??= url;
      } else if (name.contains('omnichat') && name.endsWith('.apk')) {
        androidApkUrl ??= url;
      }
    }
    DateTime? publishedAt;
    final publishedRaw = (json['published_at'] ?? '').toString();
    if (publishedRaw.isNotEmpty) {
      publishedAt = DateTime.tryParse(publishedRaw);
    }
    final htmlUrl = (json['html_url'] ?? '').toString();
    final releaseUrl = htmlUrl.startsWith('https://github.com/')
        ? htmlUrl
        : 'https://github.com/$kUpdateGithubRepo/releases/tag/$tag';
    return UpdateRelease(
      tagName: tag,
      version: version,
      releaseUrl: releaseUrl,
      notes: (json['body'] ?? '').toString(),
      publishedAt: publishedAt,
      windowsSetupUrl: windowsSetupUrl,
      androidApkUrl: androidApkUrl,
    );
  }

  /// Atom-feed fallback: only the tag (and page URL) are known, so asset URLs
  /// stay null and the UI guides the user to the release page instead.
  factory UpdateRelease.fromTagName(String tagName, String releaseUrl) {
    final tag = tagName.trim();
    final version = tag.replaceFirst(RegExp('^v', caseSensitive: false), '');
    return UpdateRelease(tagName: tag, version: version, releaseUrl: releaseUrl);
  }

  /// Strict numeric major.minor.patch comparison ('v' prefix tolerated).
  static bool isNewer(String remoteVersion, String currentVersion) {
    List<int> parseVer(String v) {
      final parts = v
          .replaceFirst(RegExp('^v', caseSensitive: false), '')
          .split('.');
      final nums = <int>[];
      for (int i = 0; i < 3; i++) {
        nums.add(i < parts.length ? int.tryParse(parts[i]) ?? 0 : 0);
      }
      return nums;
    }

    final a = parseVer(remoteVersion);
    final b = parseVer(currentVersion);
    if (a[0] != b[0]) return a[0] > b[0];
    if (a[1] != b[1]) return a[1] > b[1];
    return a[2] > b[2];
  }
}

/// Update check + (Windows) download/install state machine.
///
/// Sources of truth: the GitHub Releases API first, then the unauthenticated
/// `releases.atom` feed when the API is rate-limited or unreachable.
class UpdateProvider extends ChangeNotifier {
  UpdateProvider({http.Client? client}) : _clientOverride = client;

  final http.Client? _clientOverride;
  http.Client? _client;

  http.Client get _http => _clientOverride ?? (_client ??= http.Client());

  UpdateRelease? _available;
  UpdateRelease? get available => _available;
  bool _checking = false;
  bool get checking => _checking;
  /// Download/install failures (shown on the update card). Check failures
  /// live in [checkError] so a failed re-check never masquerades as a
  /// download bug.
  String? _error;
  String? get error => _error;

  /// Latest update-check failure (About page detail).
  String? _checkError;
  String? get checkError => _checkError;
  DateTime? _lastCheckedAt;
  DateTime? get lastCheckedAt => _lastCheckedAt;

  // Windows download/install state.
  bool _downloading = false;
  bool get downloading => _downloading;
  double _downloadProgress = 0; // 0..1
  double get downloadProgress => _downloadProgress;
  bool _downloaded = false;
  bool get downloaded => _downloaded;
  String? _downloadedPath;
  String? _downloadedVersion;
  bool _installing = false;
  bool get installing => _installing;
  bool _disposed = false;

  /// Overridable in tests (package_info_plus has no platform channel there).
  @visibleForTesting
  String? debugCurrentVersionOverride;

  /// Checks GitHub Releases for a newer OmniChat version. Automatic checks
  /// (startup) are throttled to once per [kUpdateAutoCheckThrottle]; manual
  /// checks pass `force: true`.
  Future<void> checkForUpdates({bool force = false}) async {
    if (_checking) return;
    // Set the guard before the first await so a quick double-tap cannot pass
    // the guard twice and spend two requests from GitHub's rate-limit budget.
    _checking = true;
    if (!force) {
      final last = await _lastAutoCheckMs();
      if (last != null &&
          DateTime.now().millisecondsSinceEpoch - last <
              kUpdateAutoCheckThrottle.inMilliseconds) {
        _checking = false;
        return;
      }
    }
    _checkError = null;
    _safeNotify();
    UpdateRelease? release;
    try {
      release = await _fetchLatestViaApi();
    } catch (_) {
      // The unauthenticated GitHub API is rate-limited per IP; fall back to
      // the public Atom feed before surfacing a failure.
      try {
        release = await _fetchLatestViaAtom();
      } catch (e) {
        _checkError = e.toString();
      }
    }
    _checking = false;
    _lastCheckedAt = DateTime.now();
    if (release != null) {
      await _persistLastCheck();
      final current = await _currentAppVersion();
      final hasNew =
          current == null || UpdateRelease.isNewer(release.version, current);
      final previousDownloadedVersion = _downloadedVersion;
      _available = hasNew ? release : null;
      // A different release (or none) replaced a downloaded one — drop the
      // stale downloaded-file state so the UI offers a fresh download.
      if (_downloaded &&
          (!hasNew || release.version != previousDownloadedVersion)) {
        final stalePath = _downloadedPath;
        _downloaded = false;
        _downloadedPath = null;
        _downloadedVersion = null;
        _downloadProgress = 0;
        // Don't leave a superseded installer behind in the temp directory.
        if (stalePath != null) {
          try {
            final stale = File(stalePath);
            if (await stale.exists()) await stale.delete();
          } catch (_) {}
        }
      }
    }
    _safeNotify();
  }

  Future<int?> _lastAutoCheckMs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(kUpdateLastCheckPref);
    } catch (_) {
      return null;
    }
  }

  Future<void> _persistLastCheck() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(
        kUpdateLastCheckPref,
        DateTime.now().millisecondsSinceEpoch,
      );
    } catch (_) {}
  }

  Future<String?> _currentAppVersion() async {
    if (debugCurrentVersionOverride != null) return debugCurrentVersionOverride;
    try {
      final pkg = await PackageInfo.fromPlatform();
      return pkg.version;
    } catch (_) {
      return null;
    }
  }

  Future<UpdateRelease> _fetchLatestViaApi() async {
    final resp = await _http
        .get(
          Uri.parse(kUpdateReleasesApiUrl),
          headers: const {
            'Accept': 'application/vnd.github+json',
            'User-Agent': 'OmniChat-Update-Check',
          },
        )
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) {
      throw Exception('GitHub releases API HTTP ${resp.statusCode}');
    }
    final data = jsonDecode(utf8.decode(resp.bodyBytes));
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Unexpected GitHub releases payload');
    }
    final release = UpdateRelease.fromGitHubJson(data);
    if (release.version.isEmpty) {
      throw const FormatException('GitHub release has no tag_name');
    }
    return release;
  }

  /// Atom fallback. Note: unlike `releases/latest` (which excludes
  /// prereleases), the feed lists every published release.
  Future<UpdateRelease> _fetchLatestViaAtom() async {
    final resp = await _http
        .get(Uri.parse(kUpdateReleasesAtomUrl))
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) {
      throw Exception('Releases feed HTTP ${resp.statusCode}');
    }
    final doc = XmlDocument.parse(utf8.decode(resp.bodyBytes));
    for (final entry in doc.findAllElements('entry')) {
      String href = '';
      for (final link in entry.findElements('link')) {
        final candidate = link.getAttribute('href') ?? '';
        final rel = link.getAttribute('rel');
        if (candidate.isNotEmpty && (rel == 'alternate' || rel == null)) {
          href = candidate;
          break;
        }
      }
      // Tolerate tags without a leading `v` — `isNewer` normalizes both.
      final match = RegExp(r'/releases/tag/([^/?#]+)').firstMatch(href);
      if (match == null) continue;
      return UpdateRelease.fromTagName(match.group(1)!, href);
    }
    throw const FormatException('No release entry found in the Atom feed');
  }

  /// Streams the Windows setup executable into the temp directory, reporting
  /// progress to listeners (throttled to whole percent changes). The download
  /// is verified against the release's published `.sha1` sidecar when one
  /// exists.
  ///
  /// NOTE: this installer flow targets the Inno Setup channel; MSIX/Store
  /// installs are not detected and would receive the same setup download.
  Future<void> downloadUpdate() async {
    final release = _available;
    if (release == null || _downloading || _downloaded) return;
    final url = release.windowsSetupUrl;
    if (url == null || url.isEmpty) return;
    if (kIsWeb || !Platform.isWindows) return;
    _downloading = true;
    _downloadProgress = 0;
    _error = null;
    _safeNotify();
    File? target;
    try {
      final dir = await getTemporaryDirectory();
      target = File(
        '${dir.path}${Platform.pathSeparator}OmniChat_update_${release.version}_setup.exe',
      );
      if (await target.exists()) {
        await target.delete();
      }
      final resp = await _http
          .send(http.Request('GET', Uri.parse(url)))
          .timeout(const Duration(seconds: 30));
      if (resp.statusCode != 200) {
        throw Exception('Download HTTP ${resp.statusCode}');
      }
      final sink = target.openWrite();
      var received = 0;
      final total = resp.contentLength ?? 0;
      var lastPercent = -1;
      try {
        await for (final chunk in resp.stream) {
          received += chunk.length;
          sink.add(chunk);
          if (total > 0) {
            final percent = (received / total * 100).round();
            if (percent != lastPercent) {
              lastPercent = percent;
              _downloadProgress = received / total;
              _safeNotify();
            }
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }
      if (total > 0 && received < total) {
        throw Exception('Incomplete download ($received/$total bytes)');
      }
      final expectedSha1 = await _fetchRemoteSha1(url);
      if (expectedSha1 != null) {
        final actualSha1 = await _fileSha1(target);
        if (actualSha1 != expectedSha1) {
          throw Exception('Installer checksum mismatch (SHA-1)');
        }
      }
      _downloadedPath = target.path;
      _downloadedVersion = release.version;
      _downloaded = true;
      _downloadProgress = 1;
    } catch (e) {
      _error = e.toString();
      if (target != null) {
        try {
          if (await target.exists()) await target.delete();
        } catch (_) {}
      }
    } finally {
      _downloading = false;
      _safeNotify();
    }
  }

  /// Fetches the published `.sha1` digest for [assetUrl]. Returns null when
  /// the sidecar is missing or unreachable (verification is then skipped).
  Future<String?> _fetchRemoteSha1(String assetUrl) async {
    try {
      final resp = await _http
          .get(Uri.parse('$assetUrl.sha1'))
          .timeout(const Duration(seconds: 15));
      if (resp.statusCode != 200) return null;
      final match = RegExp(r'[0-9a-fA-F]{40}').firstMatch(resp.body);
      return match?.group(0)?.toLowerCase();
    } catch (_) {
      return null;
    }
  }

  Future<String?> _fileSha1(File file) async {
    try {
      final digest = await sha1.bind(file.openRead()).first;
      return digest.toString();
    } catch (_) {
      return null;
    }
  }

  /// Windows only: schedules a silent Inno Setup install that runs after this
  /// app process exits, then exits the app. The detached PowerShell helper
  /// waits a few seconds so the installer never races the running app for
  /// file locks; installer.iss relaunches OmniChat via its postinstall entry.
  Future<void> installDownloadedUpdate() async {
    final path = _downloadedPath;
    if (!_downloaded || path == null || _installing) return;
    if (kIsWeb || !Platform.isWindows) return;
    _installing = true;
    _safeNotify();
    try {
      // PowerShell single-quoted literals escape embedded quotes by doubling.
      final quotedPath = path.replaceAll("'", "''");
      const installerArgs =
          '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /CLOSEAPPLICATIONS';
      final script =
          "Start-Sleep -Seconds 3; Start-Process -FilePath '$quotedPath' "
          "-ArgumentList '$installerArgs'";
      await Process.start(
        'powershell.exe',
        <String>[
          '-NoProfile',
          '-WindowStyle',
          'Hidden',
          '-Command',
          script,
        ],
        mode: ProcessStartMode.detached,
      );
      // Give the detached helper a moment to spawn before terminating.
      await Future<void>.delayed(const Duration(milliseconds: 500));
      exit(0);
    } catch (e) {
      _installing = false;
      _error = e.toString();
      _safeNotify();
    }
  }

  /// Opens the GitHub release page in the browser — the Android update path
  /// (grab the APK from GitHub) and the universal fallback.
  Future<void> openReleasePage() async {
    final uri = Uri.parse(_available?.releaseUrl ?? kUpdateReleasesPageUrl);
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (_) {}
  }

  /// Guards against `notifyListeners` firing after the provider was disposed
  /// (e.g. the app closes while a download or check is still in flight).
  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    try {
      _client?.close();
    } catch (_) {}
    super.dispose();
  }
}
