/// Subagent execution scheduler (docs/子代理並行實作計畫.md PR 3).
///
/// Replaces the single process-wide `SerialGate` with a bounded, ordered lock
/// DAG so pure-read helpers can run in parallel while every write / MCP / shell
/// helper still serializes per workspace:
///
/// ```
/// sessionLock -> globalSemaphore -> providerConcurrencyGuard -> workspaceRwLock
/// ```
///
/// Invariants:
/// 1. Locks are always taken in that order; a stage that observes [abort]
///    releases everything it already holds (reverse order) and never enters
///    the action.
/// 2. `maxConcurrency` defaults to 1, so the historical fully-serial behaviour
///    is the default and a setting of 1 is a no-op.
/// 3. Nothing here imports Flutter: the scheduler is unit-testable without a
///    provider tree, and the runner stays transport-free.
library;

import 'dart:async';
import 'dart:math' as math;

/// Result of one scheduled turn, including pure queue latency.
///
/// [value] is null only when the turn was aborted while queued (the action
/// never ran), mirroring the pre-PR3 `SerialGate` contract.
class GateRunResult<T> {
  const GateRunResult(this.value, this.waitMs);

  final T? value;
  final int waitMs;
}

/// One held lock. [release] must be called exactly once.
class SchedulerLease {
  SchedulerLease(this._release);

  final void Function() _release;
  bool _released = false;

  void release() {
    if (_released) return;
    _released = true;
    _release();
  }
}

/// True when [abort] already fired (best effort: a future cannot be inspected,
/// so callers race it; this only helps when the caller also passes a flag).
Future<bool> _raceAbort(Future<void> wait, Future<void>? abort) async {
  if (abort == null) {
    await wait;
    return true;
  }
  return Future.any<bool>(<Future<bool>>[
    wait.then<bool>((_) => true, onError: (_) => true),
    abort.then<bool>((_) => false, onError: (_) => false),
  ]);
}

/// Dynamic-capacity FIFO semaphore.
///
/// The capacity is supplied per acquisition so the user setting (1..3) applies
/// to the run that requested it. A waiter asking for 1 waits until the
/// semaphore is completely idle — the strictest reading, which keeps the
/// "setting 1 means serial" promise intact even if another lane asked for 3.
class GlobalSemaphore {
  int _inUse = 0;
  final List<_SemaphoreWaiter> _queue = <_SemaphoreWaiter>[];

  int get inUse => _inUse;
  int get waiting => _queue.length;

  Future<SchedulerLease?> acquire({
    required int limit,
    Future<void>? abort,
    bool Function()? isAborted,
  }) {
    if (isAborted?.call() ?? false) {
      return Future<SchedulerLease?>.value(null);
    }
    final waiter = _SemaphoreWaiter(math.max(1, limit), isAborted);
    _queue.add(waiter);
    if (abort != null) {
      unawaited(
        abort.then<void>(
          (_) => _abortWaiter(waiter),
          onError: (_) => _abortWaiter(waiter),
        ),
      );
    }
    _pump();
    // The completer is decided exactly once: either `_pump` grants a lease or
    // `_abortWaiter` completes null. No `Future.any` means a granted lease can
    // never be discarded by a racing abort.
    return waiter.future;
  }

  void _abortWaiter(_SemaphoreWaiter waiter) {
    waiter.abort();
    _queue.remove(waiter);
    _pump();
  }

  void _pump() {
    while (_queue.isNotEmpty) {
      final head = _queue.first;
      if (head.aborted) {
        _queue.removeAt(0);
        continue;
      }
      if (head.isCancelled) {
        _queue.removeAt(0);
        head.abort();
        continue;
      }
      if (_inUse >= head.limit) return;
      _queue.removeAt(0);
      _inUse++;
      head.complete(SchedulerLease(_releaseOne));
    }
  }

  void _releaseOne() {
    if (_inUse > 0) _inUse--;
    _pump();
  }
}

class _SemaphoreWaiter {
  _SemaphoreWaiter(this.limit, this.cancelCheck);

  final int limit;
  final bool Function()? cancelCheck;
  final Completer<SchedulerLease?> _completer =
      Completer<SchedulerLease?>();
  bool _aborted = false;

  Future<SchedulerLease?> get future => _completer.future;

  /// External cancellation predicate, sampled while queued.
  bool get isCancelled => cancelCheck?.call() ?? false;

  /// Internal "this waiter is done" flag (abort or queue removal).
  bool get aborted => _aborted;

  void complete(SchedulerLease lease) {
    if (!_completer.isCompleted) _completer.complete(lease);
  }

  void abort() {
    _aborted = true;
    if (!_completer.isCompleted) _completer.complete(null);
  }
}

/// Small awaitable "something changed" signal.
class _Signal {
  Completer<void> _completer = Completer<void>();

  Future<void> get future => _completer.future;

  void fire() {
    if (_completer.isCompleted) return;
    _completer.complete();
    _completer = Completer<void>();
  }
}

class _ProviderState {
  int inUse = 0;
  DateTime? cooldownUntil;
  DateTime? nextStartAt;
  Timer? wakeTimer;
  DateTime? wakeTarget;
  final _Signal signal = _Signal();
}

/// Per-provider concurrency guard with a 429 degradation window.
///
/// Normal behaviour: the provider may run up to `maxConcurrency` helpers.
/// [reportRateLimit] pins the provider to a single helper for
/// [cooldownDuration] (3 minutes) and pushes the next allowed start out by
/// [staggerInterval] so the retry burst does not fire simultaneously. Only the
/// reported provider degrades; siblings on other providers keep their slots,
/// and helpers already running are never interrupted.
class ProviderConcurrencyGuard {
  ProviderConcurrencyGuard({
    DateTime Function()? clock,
    this.cooldownDuration = const Duration(minutes: 3),
    this.staggerInterval = const Duration(milliseconds: 250),
  }) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final Duration cooldownDuration;
  final Duration staggerInterval;

  final Map<String, _ProviderState> _states = <String, _ProviderState>{};

  bool isCoolingDown(String providerKey) {
    final state = _states[providerKey];
    if (state == null) return false;
    final until = state.cooldownUntil;
    if (until == null) return false;
    if (!_clock().isBefore(until)) {
      state.cooldownUntil = null;
      return false;
    }
    return true;
  }

  /// Concurrency currently allowed for [providerKey].
  int effectiveLimit(String providerKey, int maxConcurrency) =>
      isCoolingDown(providerKey) ? 1 : math.max(1, maxConcurrency);

  int inUse(String providerKey) => _states[providerKey]?.inUse ?? 0;

  /// Mark [providerKey] rate limited: 3-minute degradation window (extended by
  /// a longer `Retry-After`) plus a staggered next start.
  void reportRateLimit(String providerKey, {int? retryAfterMs}) {
    if (providerKey.isEmpty) return;
    final state = _stateFor(providerKey);
    final now = _clock();
    var until = now.add(cooldownDuration);
    if (retryAfterMs != null && retryAfterMs > 0) {
      final hinted = now.add(Duration(milliseconds: retryAfterMs));
      if (hinted.isAfter(until)) until = hinted;
    }
    final current = state.cooldownUntil;
    // max(now + cooldown, now + retryAfter) — never shorten an active window.
    state.cooldownUntil = current == null || until.isAfter(current)
        ? until
        : current;
    // Pace the next start by the retry hint when it is longer than the normal
    // stagger, but never pull an already-scheduled start earlier.
    final staggerMs = math.max(
      staggerInterval.inMilliseconds,
      math.min(retryAfterMs ?? 0, 60000),
    );
    final next = now.add(Duration(milliseconds: staggerMs));
    final existing = state.nextStartAt;
    if (existing == null || next.isAfter(existing)) {
      state.nextStartAt = next;
    }
    state.signal.fire();
    _armWake(state);
  }

  /// Wait for a slot on [providerKey]. Returns null when aborted while queued.
  Future<SchedulerLease?> acquire({
    required String providerKey,
    required int maxConcurrency,
    Future<void>? abort,
    bool Function()? isAborted,
  }) async {
    if (providerKey.isEmpty) return SchedulerLease(() {});
    while (true) {
      if (isAborted?.call() ?? false) return null;
      final state = _stateFor(providerKey);
      final limit = effectiveLimit(providerKey, maxConcurrency);
      if (state.inUse < limit && !_isStaggered(state)) {
        state.inUse++;
        // Only a parallel lane pays the start stagger. Never clear an existing
        // timestamp here: `_armWake` prunes expired values, and wiping a future
        // one would silently break a pending retry hint.
        if (limit > 1) {
          state.nextStartAt = _clock().add(staggerInterval);
        }
        return SchedulerLease(() {
          if (state.inUse > 0) state.inUse--;
          state.signal.fire();
        });
      }
      final signal = state.signal.future;
      _armWake(state);
      final alive = await _raceAbort(signal, abort);
      if (!alive || (isAborted?.call() ?? false)) return null;
    }
  }

  _ProviderState _stateFor(String providerKey) =>
      _states.putIfAbsent(providerKey, _ProviderState.new);

  bool _isStaggered(_ProviderState state) {
    final next = state.nextStartAt;
    return next != null && _clock().isBefore(next);
  }

  /// Stagger and cooldown expiry both need a nudge. Keep the timer pointed at
  /// the earliest transition that is still in the future; a later target never
  /// cancels an earlier one, and an earlier target always reschedules.
  void _armWake(_ProviderState state) {
    final now = _clock();
    DateTime? earliest;
    final next = state.nextStartAt;
    if (next != null) {
      if (!next.isAfter(now)) {
        state.nextStartAt = null;
      } else {
        earliest = next;
      }
    }
    final cooldown = state.cooldownUntil;
    if (cooldown != null) {
      if (!cooldown.isAfter(now)) {
        state.cooldownUntil = null;
      } else if (earliest == null || cooldown.isBefore(earliest)) {
        earliest = cooldown;
      }
    }
    if (earliest == null) {
      state.wakeTimer?.cancel();
      state.wakeTimer = null;
      state.wakeTarget = null;
      return;
    }
    final current = state.wakeTarget;
    if (state.wakeTimer != null &&
        current != null &&
        !earliest.isBefore(current)) {
      return;
    }
    state.wakeTimer?.cancel();
    state.wakeTarget = earliest;
    state.wakeTimer = Timer(earliest.difference(now), () {
      state.wakeTimer = null;
      state.wakeTarget = null;
      state.signal.fire();
      _armWake(state);
    });
  }
}

class _RwWaiter {
  _RwWaiter(this.write, this.cancelCheck);

  final bool write;
  final bool Function()? cancelCheck;
  final Completer<SchedulerLease?> completer =
      Completer<SchedulerLease?>();

  bool get isCancelled => cancelCheck?.call() ?? false;
}

class _RwState {
  int readers = 0;
  bool writer = false;
  final List<_RwWaiter> queue = <_RwWaiter>[];
}

/// FIFO readers/writer lock bucketed by workspace path.
///
/// Pure-read helpers share the read side; anything that may write (write /
/// MCP / shell tools, an unknown tool) takes the write side and therefore
/// excludes every other helper in the same workspace. Different workspaces
/// never block each other. FIFO ordering prevents writer starvation.
class WorkspaceRwLock {
  final Map<String, _RwState> _buckets = <String, _RwState>{};

  /// Normalise a workspace path into a lock bucket.
  static String bucketFor(String? workspacePath) {
    final raw = (workspacePath ?? '').trim();
    if (raw.isEmpty) return '<none>';
    var normalised = raw.replaceAll('\\', '/');
    while (normalised.length > 1 && normalised.endsWith('/')) {
      normalised = normalised.substring(0, normalised.length - 1);
    }
    return normalised.toLowerCase();
  }

  Future<SchedulerLease?> acquire({
    required String bucket,
    required bool write,
    Future<void>? abort,
    bool Function()? isAborted,
  }) async {
    if (isAborted?.call() ?? false) return null;
    final state = _buckets.putIfAbsent(bucket, _RwState.new);
    if (state.queue.isEmpty && !state.writer && (!write || state.readers == 0)) {
      return _grant(bucket, state, write);
    }
    final waiter = _RwWaiter(write, isAborted);
    state.queue.add(waiter);
    if (abort != null) {
      unawaited(
        abort.then<void>(
          (_) => _abortWaiter(bucket, state, waiter),
          onError: (_) => _abortWaiter(bucket, state, waiter),
        ),
      );
    }
    _pump(bucket, state);
    return waiter.completer.future;
  }

  int readersFor(String bucket) => _buckets[bucket]?.readers ?? 0;
  bool isWriteLocked(String bucket) => _buckets[bucket]?.writer ?? false;

  /// Number of live workspace buckets (test/diagnostic visibility).
  int get bucketCount => _buckets.length;

  void _abortWaiter(String bucket, _RwState state, _RwWaiter waiter) {
    state.queue.remove(waiter);
    if (!waiter.completer.isCompleted) waiter.completer.complete(null);
    _pump(bucket, state);
    _maybeDrop(bucket, state);
  }

  SchedulerLease _grant(String bucket, _RwState state, bool write) {
    if (write) {
      state.writer = true;
    } else {
      state.readers++;
    }
    return SchedulerLease(() {
      if (write) {
        state.writer = false;
      } else if (state.readers > 0) {
        state.readers--;
      }
      _pump(bucket, state);
      _maybeDrop(bucket, state);
    });
  }

  void _pump(String bucket, _RwState state) {
    while (state.queue.isNotEmpty) {
      final head = state.queue.first;
      if (head.completer.isCompleted) {
        state.queue.removeAt(0);
        continue;
      }
      if (head.isCancelled) {
        state.queue.removeAt(0);
        head.completer.complete(null);
        continue;
      }
      if (head.write) {
        if (state.writer || state.readers > 0) return;
        state.queue.removeAt(0);
        head.completer.complete(_grant(bucket, state, true));
        return;
      }
      if (state.writer) return;
      state.queue.removeAt(0);
      head.completer.complete(_grant(bucket, state, false));
    }
  }

  /// Drop an idle bucket so long-lived workspaces do not leak lock state.
  void _maybeDrop(String bucket, _RwState state) {
    if (state.readers == 0 &&
        !state.writer &&
        state.queue.isEmpty &&
        identical(_buckets[bucket], state)) {
      _buckets.remove(bucket);
    }
  }
}

/// The lock DAG every subagent run goes through.
///
/// `runMeasured` acquires `sessionLock -> globalSemaphore ->
/// providerConcurrencyGuard -> workspaceRwLock`, measures ONLY the queue
/// latency (`gateWaitMs`), and holds the leases until the action finishes
/// (the runner keeps that action alive through `toolSettleGrace`).
class SubagentExecutionScheduler {
  SubagentExecutionScheduler({
    DateTime Function()? clock,
    Duration providerCooldownDuration = const Duration(minutes: 3),
    Duration providerStaggerInterval = const Duration(milliseconds: 250),
  }) : globalSemaphore = GlobalSemaphore(),
       providerGuard = ProviderConcurrencyGuard(
         clock: clock,
         cooldownDuration: providerCooldownDuration,
         staggerInterval: providerStaggerInterval,
       ),
       workspaceLock = WorkspaceRwLock();

  /// Process-wide instance used by production runs.
  static final SubagentExecutionScheduler shared =
      SubagentExecutionScheduler();

  final GlobalSemaphore globalSemaphore;
  final ProviderConcurrencyGuard providerGuard;
  final WorkspaceRwLock workspaceLock;

  /// One 1-slot semaphore per resuming session id (bounded by the session
  /// store's LRU 8 / TTL 30 min).
  final Map<String, GlobalSemaphore> _sessionGates =
      <String, GlobalSemaphore>{};

  /// Number of live per-session gates (test/diagnostic visibility).
  int get sessionGateCount => _sessionGates.length;

  /// Degrade [providerKey] after a 429. Only affects NEW helpers.
  void reportRateLimit(String providerKey, {int? retryAfterMs}) =>
      providerGuard.reportRateLimit(providerKey, retryAfterMs: retryAfterMs);

  bool isProviderCoolingDown(String providerKey) =>
      providerGuard.isCoolingDown(providerKey);

  Future<GateRunResult<T>> runMeasured<T>(
    Future<T> Function() action, {
    required bool readOnly,
    String? workspacePath,
    String? providerKey,
    String? sessionId,
    int maxConcurrency = 1,
    Future<void>? abort,
    bool Function()? isAborted,
  }) async {
    final stopwatch = Stopwatch()..start();
    final leases = <SchedulerLease>[];

    GateRunResult<T> aborted() {
      stopwatch.stop();
      return GateRunResult<T>(null, stopwatch.elapsedMilliseconds);
    }

    void releaseAll() {
      for (final lease in leases.reversed) {
        lease.release();
      }
      leases.clear();
    }

    final sessionKey = (sessionId ?? '').trim();
    if (sessionKey.isNotEmpty) {
      final gate = _sessionGates.putIfAbsent(sessionKey, GlobalSemaphore.new);
      final lease = await gate.acquire(
        limit: 1,
        abort: abort,
        isAborted: isAborted,
      );
      if (lease == null) {
        if (gate.inUse == 0 &&
            gate.waiting == 0 &&
            identical(_sessionGates[sessionKey], gate)) {
          _sessionGates.remove(sessionKey);
        }
        return aborted();
      }
      leases.add(
        SchedulerLease(() {
          lease.release();
          if (gate.inUse == 0 &&
              gate.waiting == 0 &&
              identical(_sessionGates[sessionKey], gate)) {
            _sessionGates.remove(sessionKey);
          }
        }),
      );
    }

    final semaphoreLease = await globalSemaphore.acquire(
      limit: maxConcurrency,
      abort: abort,
      isAborted: isAborted,
    );
    if (semaphoreLease == null) {
      releaseAll();
      return aborted();
    }
    leases.add(semaphoreLease);

    final providerLease = await providerGuard.acquire(
      providerKey: (providerKey ?? '').trim(),
      maxConcurrency: maxConcurrency,
      abort: abort,
      isAborted: isAborted,
    );
    if (providerLease == null) {
      releaseAll();
      return aborted();
    }
    leases.add(providerLease);

    final workspaceLease = await workspaceLock.acquire(
      bucket: WorkspaceRwLock.bucketFor(workspacePath),
      write: !readOnly,
      abort: abort,
      isAborted: isAborted,
    );
    if (workspaceLease == null) {
      releaseAll();
      return aborted();
    }
    leases.add(workspaceLease);

    if (isAborted?.call() ?? false) {
      releaseAll();
      return aborted();
    }

    stopwatch.stop();
    final waitMs = stopwatch.elapsedMilliseconds;
    try {
      return GateRunResult<T>(await action(), waitMs);
    } finally {
      releaseAll();
    }
  }
}
