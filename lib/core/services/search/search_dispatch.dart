import 'dart:async';
import 'dart:convert';

/// Multi-provider search dispatch engine (fallback backup + round-robin).
///
/// Pure Dart on purpose — no Flutter imports — so the whole engine is unit
/// testable without bindings (mirrors the `WorkspaceConfig` pattern of
/// keeping small models/codecs outside the Flutter tree).
///
/// State (round-robin cursor + 429 cooldown table) lives in memory for the
/// app lifecycle and resets on restart, matching the existing "ephemeral
/// connection test results" pattern.

/// How multiple selected search providers are dispatched.
enum SearchDispatchMode { fallback, roundRobin }

extension SearchDispatchModeCodec on SearchDispatchMode {
  String get value => switch (this) {
    SearchDispatchMode.fallback => 'fallback',
    SearchDispatchMode.roundRobin => 'round_robin',
  };

  static SearchDispatchMode fromValue(
    String? value, {
    SearchDispatchMode fallback = SearchDispatchMode.fallback,
  }) {
    return switch (value) {
      'fallback' => SearchDispatchMode.fallback,
      'round_robin' => SearchDispatchMode.roundRobin,
      _ => fallback,
    };
  }
}

/// One selectable provider candidate for a dispatch run. [name] is the
/// display name used in user/LLM facing messages.
class SearchDispatchCandidate {
  const SearchDispatchCandidate({required this.id, required this.name});

  final String id;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is SearchDispatchCandidate && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);
}

/// Lightweight failure taxonomy. All three kinds trigger switching to the
/// next provider; only [rateLimit] additionally starts a cooldown.
enum SearchFailureKind { rateLimit, timeout, generic }

final RegExp _rateLimitPattern = RegExp(
  r'429|rate.?limit|too many requests',
  caseSensitive: false,
);
final RegExp _timeoutPattern = RegExp(
  r'timeout|timed out',
  caseSensitive: false,
);

/// Classify a provider failure from its exception/string message. Intended
/// to work against the existing 24 providers' raw exception strings without
/// changing any of them.
SearchFailureKind classifySearchFailure(Object error) {
  final text = error.toString().toLowerCase();
  if (_rateLimitPattern.hasMatch(text)) return SearchFailureKind.rateLimit;
  if (_timeoutPattern.hasMatch(text)) return SearchFailureKind.timeout;
  return SearchFailureKind.generic;
}

/// One failed attempt, kept for the aggregate error payload.
class SearchAttemptFailure {
  const SearchAttemptFailure({
    required this.candidate,
    required this.kind,
    required this.message,
  });

  final SearchDispatchCandidate candidate;
  final SearchFailureKind kind;
  final String message;
}

/// Result of a dispatch run. [value] is the successful attempt's payload
/// (null when every candidate failed). [provider] is the candidate that
/// served it and [fallbackFrom] the provider the search originally started
/// with when the success came from a later attempt (null otherwise).
class SearchDispatchOutcome<T> {
  const SearchDispatchOutcome({
    this.value,
    this.provider,
    this.fallbackFrom,
    this.failures = const <SearchAttemptFailure>[],
  });

  final T? value;
  final SearchDispatchCandidate? provider;
  final SearchDispatchCandidate? fallbackFrom;
  final List<SearchAttemptFailure> failures;

  bool get succeeded => value != null;
}

/// App-wide 429 cooldown table (60 s by default). Shared by search dispatch
/// and the Tier-2 web fetch source service so a rate-limited provider is
/// skipped by both.
class ProviderCooldown {
  ProviderCooldown({
    DateTime Function()? clock,
    this.duration = const Duration(seconds: 60),
  }) : _clock = clock ?? DateTime.now;

  /// Process-wide table used by web fetch (search keeps its dispatcher-local
  /// table for deterministic unit tests).
  static final ProviderCooldown shared = ProviderCooldown();

  final DateTime Function() _clock;
  final Duration duration;
  final Map<String, DateTime> _until = <String, DateTime>{};

  bool isCoolingDown(String id) {
    final until = _until[id];
    if (until == null) return false;
    if (!_clock().isBefore(until)) {
      _until.remove(id);
      return false;
    }
    return true;
  }

  void mark(String id) {
    _until[id] = _clock().add(duration);
  }

  void clear() => _until.clear();
}

/// In-memory dispatch state machine: orders candidates per mode, walks them
/// until one succeeds, records 429 cooldowns and advances the round-robin
/// cursor **as soon as the candidate order is claimed** (docs/子代理並行實作
/// 計畫.md PR 2).
///
/// Contract for the cursor (changed in PR 2): `dispatch()` increments the
/// cursor immediately after [orderCandidates] returns, BEFORE any async
/// attempt. Parallel `researcher` subagents therefore fan out over different
/// providers instead of all starting on the same one. `orderCandidates()`
/// itself stays a pure query with no side effects.
///
/// Concurrency guards:
/// - one in-flight request per provider ([_providerGates]); different
///   providers still run fully in parallel;
/// - a light per-provider request interval ([minProviderInterval], zero by
///   default for deterministic tests) so a burst of helpers cannot machine-gun
///   one vendor;
/// - the cooldown table is a single [ProviderCooldown] instance (shared with
///   `web_fetch` in production), so the two features never disagree about a
///   429.
class SearchDispatcher {
  SearchDispatcher({
    DateTime Function()? clock,
    this.cooldownDuration = const Duration(seconds: 60),
    this.minProviderInterval = Duration.zero,
    this.rateLimitedProviderInterval = const Duration(milliseconds: 1500),
    ProviderCooldown? cooldown,
  }) : _clock = clock ?? DateTime.now,
       _cooldown = cooldown ??
           ProviderCooldown(
             clock: clock ?? DateTime.now,
             duration: cooldownDuration,
           );

  final DateTime Function() _clock;

  /// How long a rate-limited provider is skipped before being retried. Only
  /// used when no explicit [ProviderCooldown] was injected.
  final Duration cooldownDuration;

  /// Minimum gap between two requests to the same provider (400 ms in
  /// production). `Duration.zero` keeps unit tests deterministic.
  final Duration minProviderInterval;

  /// Interval applied when the provider is currently rate-limit cooling down.
  final Duration rateLimitedProviderInterval;

  final ProviderCooldown _cooldown;
  final Map<String, DateTime> _lastRequestEndedAt = <String, DateTime>{};
  final Map<String, _ProviderGate> _providerGates = <String, _ProviderGate>{};
  int _roundRobinCursor = 0;

  /// True while [candidateId] is rate-limit cooling down.
  bool isInCooldown(String candidateId) =>
      _cooldown.isCoolingDown(candidateId);

  /// Build the attempt order for one search.
  ///
  /// [candidates] arrive in priority order (service-list order; first =
  /// primary provider). Fallback keeps that order; round-robin rotates the
  /// start point by the in-memory cursor. Providers in 429 cooldown are
  /// skipped — unless every candidate is cooling down, in which case the
  /// full order is returned (never fail the search because of the table).
  List<SearchDispatchCandidate> orderCandidates(
    List<SearchDispatchCandidate> candidates,
    SearchDispatchMode mode,
  ) {
    if (candidates.isEmpty) return const <SearchDispatchCandidate>[];
    var ordered = List<SearchDispatchCandidate>.of(candidates);
    if (mode == SearchDispatchMode.roundRobin && ordered.length > 1) {
      final start = _roundRobinCursor % ordered.length;
      ordered = <SearchDispatchCandidate>[
        ...ordered.sublist(start),
        ...ordered.sublist(0, start),
      ];
    }
    final active = ordered
        .where((c) => !isInCooldown(c.id))
        .toList(growable: false);
    return active.isEmpty ? ordered : active;
  }

  /// Try [candidates] in order until one [attempt] succeeds. Every failure
  /// switches to the next candidate (rate-limit failures also start the
  /// cooldown). The round-robin cursor is claimed up-front (see the class doc).
  ///
  /// Each candidate's attempt runs behind its own serial gate, so one vendor
  /// never receives two concurrent requests. After the gate is granted the
  /// cooldown table is re-checked: a provider that went into 429 cooldown while
  /// this dispatch was queued is skipped (as long as another candidate is
  /// available) instead of walking straight into the same 429.
  Future<SearchDispatchOutcome<T>> dispatch<T>({
    required List<SearchDispatchCandidate> candidates,
    required SearchDispatchMode mode,
    required Future<T> Function(SearchDispatchCandidate candidate) attempt,
  }) async {
    final ordered = orderCandidates(candidates, mode);
    final failures = <SearchAttemptFailure>[];
    if (ordered.isEmpty) {
      return SearchDispatchOutcome<T>(failures: failures);
    }
    // Claim the rotation NOW: a concurrent dispatch that starts while this one
    // is awaiting its first attempt must already see the advanced cursor.
    _roundRobinCursor++;

    SearchDispatchCandidate? firstTried;
    for (final candidate in ordered) {
      final gate = _providerGates.putIfAbsent(
        candidate.id,
        _ProviderGate.new,
      );
      final lease = await gate.acquire();
      try {
        // The first candidate this dispatch reaches is the "originally
        // preferred" provider, even when it is skipped for a cooldown.
        firstTried ??= candidate;
        if (isInCooldown(candidate.id) && _hasAlternative(ordered, candidate)) {
          failures.add(
            SearchAttemptFailure(
              candidate: candidate,
              kind: SearchFailureKind.rateLimit,
              message: 'Skipped: the provider is cooling down after a 429.',
            ),
          );
          continue;
        }
        await _waitForInterval(candidate.id);
        try {
          final value = await attempt(candidate);
          return SearchDispatchOutcome<T>(
            value: value,
            provider: candidate,
            fallbackFrom: identical(firstTried, candidate) ? null : firstTried,
            failures: failures,
          );
        } catch (e) {
          final kind = classifySearchFailure(e);
          if (kind == SearchFailureKind.rateLimit) {
            _cooldown.mark(candidate.id);
          }
          failures.add(
            SearchAttemptFailure(
              candidate: candidate,
              kind: kind,
              message: e.toString(),
            ),
          );
        } finally {
          _lastRequestEndedAt[candidate.id] = _clock();
        }
      } finally {
        lease.release();
      }
    }
    return SearchDispatchOutcome<T>(failures: failures);
  }

  /// True when at least one other candidate can serve the search right now.
  /// When every candidate is cooling down the caller must still try (never
  /// fail a search because of the table).
  bool _hasAlternative(
    List<SearchDispatchCandidate> ordered,
    SearchDispatchCandidate current,
  ) {
    for (final other in ordered) {
      if (other.id == current.id) continue;
      if (!isInCooldown(other.id)) return true;
    }
    return false;
  }

  /// Space out two requests to the same provider.
  ///
  /// A single main-conversation search is far apart from the previous one, so
  /// this is a no-op there (zero extra latency); it only shapes bursts from
  /// parallel `researcher` helpers. Never sleeps behind the provider gate for
  /// a rate-limit "last resort" retry — that would stall every sibling that
  /// shares the vendor.
  Future<void> _waitForInterval(String candidateId) async {
    final interval = isInCooldown(candidateId)
        ? rateLimitedProviderInterval
        : minProviderInterval;
    if (interval <= Duration.zero) return;
    final last = _lastRequestEndedAt[candidateId];
    if (last == null) return;
    final wait = interval - _clock().difference(last);
    if (wait <= Duration.zero) return;
    await Future<void>.delayed(wait);
  }

  /// Aggregate error payload for all-failed searches. Keeps the existing
  /// `{'error': ...}` shape and lists every attempted provider with its
  /// failure reason.
  static String buildAggregateErrorJson(List<SearchAttemptFailure> failures) {
    if (failures.isEmpty) {
      return jsonEncode({'error': 'No search services configured'});
    }
    final summary = failures
        .map((f) => '${f.candidate.name}: ${f.message}')
        .join('; ');
    return jsonEncode({
      'error': 'Search failed: all providers failed ($summary)',
      'attempts': [
        for (final f in failures)
          {
            'provider': f.candidate.name,
            ...switch (f.kind) {
              SearchFailureKind.rateLimit => const {'type': 'rate_limit'},
              SearchFailureKind.timeout => const {'type': 'timeout'},
              SearchFailureKind.generic => const <String, String>{},
            },
            'reason': f.message,
          },
      ],
    });
  }
}

/// FIFO mutex for one search provider.
///
/// Deliberately tiny: one in-flight request per vendor, queued in call order.
class _ProviderGate {
  Future<void> _tail = Future<void>.value();

  /// Resolves with a lease once the previous holder finished. The caller MUST
  /// release it in a `finally`. Unlike `SerialGate` this gate is not abortable:
  /// a search attempt is a single HTTP request the dispatcher cannot cancel.
  Future<_GateLease> acquire() {
    final previous = _tail;
    final release = Completer<void>();
    _tail = release.future;
    return previous.then((_) => _GateLease(release));
  }
}

class _GateLease {
  _GateLease(this._release);
  final Completer<void> _release;

  void release() {
    if (!_release.isCompleted) _release.complete();
  }
}
