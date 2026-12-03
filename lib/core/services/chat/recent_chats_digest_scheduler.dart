import 'dart:async';

import '../logging/flutter_logger.dart';

/// Per-conversation idle debounce for digest generation.
///
/// A turn end only schedules work; the digest is produced once the
/// conversation has been quiet for [debounce] (default 120 s) or when the app
/// leaves the foreground / the user leaves the conversation ([flush]).
///
/// This is the structural fix for the legacy "every 5 messages" trigger: a
/// busy conversation no longer rewrites its digest mid-conversation, so other
/// conversations that reference it do not get their frozen snapshot
/// invalidated (evaluation §5.6).
class RecentChatsDigestScheduler {
  RecentChatsDigestScheduler({
    required this._run,
    this.debounce = const Duration(seconds: 120),
  });

  final Future<void> Function(String conversationId) _run;
  final Duration debounce;

  final Map<String, Timer> _timers = <String, Timer>{};
  final Set<String> _running = <String>{};
  final Set<String> _rerun = <String>{};
  bool _disposed = false;

  bool get hasPending => _timers.isNotEmpty;

  /// Schedules (or re-schedules) the digest for [conversationId]. Any new
  /// turn cancels the previous timer.
  void schedule(String conversationId) {
    if (_disposed || conversationId.isEmpty) return;
    _timers.remove(conversationId)?.cancel();
    _timers[conversationId] = Timer(debounce, () {
      _timers.remove(conversationId);
      unawaited(_execute(conversationId));
    });
  }

  /// Runs a pending digest immediately (app background / conversation
  /// switch). A no-op when nothing is pending.
  Future<void> flush(String conversationId) async {
    if (_disposed || conversationId.isEmpty) return;
    final timer = _timers.remove(conversationId);
    if (timer == null) return;
    timer.cancel();
    await _execute(conversationId);
  }

  /// Flushes every pending conversation. Failures are isolated per
  /// conversation — one broken provider call must not block the rest.
  Future<void> flushAll() async {
    final ids = _timers.keys.toList(growable: false);
    for (final id in ids) {
      await flush(id);
    }
  }

  Future<void> _execute(String conversationId) async {
    if (_running.contains(conversationId)) {
      // A turn landed while the old digest was still generating; re-run once
      // it finishes so the newest messages are covered.
      _rerun.add(conversationId);
      return;
    }
    _running.add(conversationId);
    try {
      await _run(conversationId);
    } catch (error) {
      FlutterLogger.log(
        'recent-chats digest failed for $conversationId: $error',
        tag: 'recent-chats',
      );
    } finally {
      _running.remove(conversationId);
      if (_rerun.remove(conversationId) && !_disposed) {
        await _execute(conversationId);
      }
    }
  }

  void dispose() {
    _disposed = true;
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
    _rerun.clear();
  }
}
