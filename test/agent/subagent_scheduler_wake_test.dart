import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/services/agent/subagent_scheduler.dart';

void main() {
  test(
    'cooldown expiry wakes a queued waiter even after the stagger passed',
    () {
      fakeAsync((async) {
        final clock = async.getClock(DateTime(2026, 1, 1));
        final guard = ProviderConcurrencyGuard(
          clock: () => clock.now(),
          cooldownDuration: const Duration(minutes: 3),
          staggerInterval: const Duration(milliseconds: 250),
        );

        SchedulerLease? first;
        guard.acquire(providerKey: 'p', maxConcurrency: 2).then((lease) {
          first = lease;
        });
        async.flushMicrotasks();
        expect(first, isNotNull);

        guard.reportRateLimit('p');

        SchedulerLease? second;
        var secondDone = false;
        guard.acquire(providerKey: 'p', maxConcurrency: 2).then((lease) {
          second = lease;
          secondDone = true;
        });
        async.flushMicrotasks();
        expect(secondDone, isFalse);

        async.elapse(const Duration(minutes: 3));
        async.flushMicrotasks();
        expect(secondDone, isTrue);
        expect(second, isNotNull);

        first!.release();
        second!.release();
      });
    },
  );

  test('a short stagger reschedules an existing long cooldown timer', () {
    fakeAsync((async) {
      final clock = async.getClock(DateTime(2026, 1, 1));
      final guard = ProviderConcurrencyGuard(
        clock: () => clock.now(),
        cooldownDuration: const Duration(minutes: 10),
        staggerInterval: const Duration(milliseconds: 250),
      );

      guard.reportRateLimit('p');
      async.elapse(const Duration(milliseconds: 250));
      async.flushMicrotasks();

      async.elapse(const Duration(minutes: 1));
      guard.reportRateLimit('p');

      SchedulerLease? lease;
      var done = false;
      guard.acquire(providerKey: 'p', maxConcurrency: 2).then((value) {
        lease = value;
        done = true;
      });
      async.flushMicrotasks();
      expect(done, isFalse);

      async.elapse(const Duration(milliseconds: 300));
      async.flushMicrotasks();
      expect(done, isTrue);
      expect(lease, isNotNull);
      lease!.release();
    });
  });
}
