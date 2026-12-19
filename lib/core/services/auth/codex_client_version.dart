// Dynamic Codex client version (plan P0-3).
//
// The pinned [ProviderOAuthConstants.codexClientVersion] is the floor. The
// latest stable version published at `registry.npmjs.org/@openai/codex/latest`
// is fetched at most every 6 hours (5-minute retry after a failure) and only
// accepted when it is a strict `x.y.z` semver at or above the floor. Network
// failures are silent and leave the previous snapshot (or the floor) in place.
//
// Only a successful check is persisted (`checkedAt`). The 6-hour throttle and
// the 5-minute failure backoff are in-memory state, so a fresh app launch may
// retry once immediately (bounded to one npm request per launch).
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/provider_oauth.dart';

/// Device-local cache key (listed in `_localOnlyKeys`; never backed up).
const String codexClientVersionPrefsKey = 'codex_client_version_v1';

class CodexClientVersion extends ChangeNotifier {
  CodexClientVersion({
    http.Client Function()? clientFactory,
    Future<SharedPreferences> Function()? prefsLoader,
    DateTime Function()? now,
  }) : _clientFactory = clientFactory ?? http.Client.new,
       _prefsLoader = prefsLoader ?? SharedPreferences.getInstance,
       _now = now ?? DateTime.now;

  static final CodexClientVersion instance = CodexClientVersion();

  static final Uri latestUri = Uri.parse(
    'https://registry.npmjs.org/@openai/codex/latest',
  );
  static const Duration refreshInterval = Duration(hours: 6);
  static const Duration retryInterval = Duration(minutes: 5);
  static const Duration requestTimeout = Duration(seconds: 5);
  static final RegExp _stableVersion = RegExp(r'^\d{1,9}\.\d{1,9}\.\d{1,9}$');

  /// The floor is the single source of truth in [ProviderOAuthConstants].
  static const String floorVersion = ProviderOAuthConstants.codexClientVersion;
  static final List<int> _floor = floorVersion
      .split('.')
      .map(int.parse)
      .toList();

  final http.Client Function() _clientFactory;
  final Future<SharedPreferences> Function() _prefsLoader;
  final DateTime Function() _now;

  String _version = floorVersion;
  int _revision = 0;
  DateTime? _nextCheck;
  Future<SharedPreferences?>? _cache;
  Future<void>? _checking;

  /// Current adopted version: `max(floor, cached/fetched stable version)`.
  String get version => _version;

  /// Bumped whenever [version] advances; useful to detect stale wire data.
  int get revision => _revision;

  /// Returns the current snapshot version, loading the cached record once.
  Future<String> current() async {
    await (_cache ??= _loadCache());
    return _version;
  }

  /// Refreshes from npm when the 6-hour gate allows (or [force] is true).
  ///
  /// Concurrent calls share one in-flight request. A failed check is retried
  /// no sooner than 5 minutes later.
  Future<void> refresh({bool force = false}) async {
    final prefs = await (_cache ??= _loadCache());
    final pending = _checking;
    if (pending != null) {
      await pending;
      return;
    }
    final next = _nextCheck;
    if (!force && next != null && next.isAfter(_now())) return;
    final request = _checkLatest(prefs);
    _checking = request;
    try {
      await request;
    } finally {
      if (identical(_checking, request)) _checking = null;
    }
  }

  Future<SharedPreferences?> _loadCache() async {
    SharedPreferences? prefs;
    try {
      prefs = await _prefsLoader();
      final raw = prefs.getString(codexClientVersionPrefsKey);
      if (raw == null || raw.trim().isEmpty) return prefs;
      final record = jsonDecode(raw);
      if (record is! Map) return prefs;
      if (!_adopt(record['version'])) return prefs;
      final checkedAtRaw = record['checkedAt'];
      if (checkedAtRaw is num) {
        final checkedAt = DateTime.fromMillisecondsSinceEpoch(
          checkedAtRaw.toInt(),
        );
        if (!checkedAt.isAfter(_now())) {
          _nextCheck = checkedAt.add(refreshInterval);
        }
      }
    } catch (_) {
      // Corrupt cache or unavailable preferences: keep the floor.
    }
    return prefs;
  }

  Future<void> _checkLatest(SharedPreferences? prefs) async {
    _nextCheck = _now().add(retryInterval);
    try {
      final client = _clientFactory();
      try {
        final request = http.Request('GET', latestUri)
          ..followRedirects = false
          ..headers['Accept'] = 'application/json';
        final response = await client
            .send(request)
            .then(http.Response.fromStream)
            .timeout(requestTimeout);
        if (response.statusCode != 200) return;
        final data = jsonDecode(response.body);
        if (data is! Map || !_adopt(data['version'])) return;
      } finally {
        client.close();
      }
      final now = _now();
      _nextCheck = now.add(refreshInterval);
      await prefs?.setString(
        codexClientVersionPrefsKey,
        jsonEncode(<String, dynamic>{
          'version': _version,
          'checkedAt': now.millisecondsSinceEpoch,
        }),
      );
    } catch (_) {
      // Offline / timeout / malformed payload: keep retrying after 5 minutes.
    }
  }

  /// Validates [candidate] and advances the snapshot when it is strictly newer
  /// than the current version and at or above the floor. Returns false only
  /// for syntactically invalid candidates.
  bool _adopt(Object? candidate) {
    if (candidate is! String) return false;
    final match = _stableVersion.matchAsPrefix(candidate);
    if (match == null || match.end != candidate.length) return false;
    final latest = candidate.split('.').map(int.parse).toList();
    final vsFloor = _compare(latest, _floor);
    if (vsFloor < 0) {
      return true; // valid semver, but never downgrade below floor
    }
    final accepted = vsFloor == 0 ? floorVersion : candidate;
    final currentParts = _version.split('.').map(int.parse).toList();
    if (_compare(accepted.split('.').map(int.parse).toList(), currentParts) >
        0) {
      _version = accepted;
      _revision += 1;
      notifyListeners();
    }
    return true;
  }

  static int _compare(List<int> a, List<int> b) {
    for (var i = 0; i < 3; i++) {
      final delta = (i < a.length ? a[i] : 0) - (i < b.length ? b[i] : 0);
      if (delta != 0) return delta > 0 ? 1 : -1;
    }
    return 0;
  }
}
