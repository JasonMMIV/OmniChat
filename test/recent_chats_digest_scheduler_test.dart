import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:OmniChat/core/services/chat/recent_chats_digest_scheduler.dart';

void main() {
  const debounce = Duration(seconds: 120);

  test('waits for the idle debounce before running', () {
    fakeAsync((async) {
      final runs = <String>[];
      final scheduler = RecentChatsDigestScheduler(
        run: (id) async => runs.add(id),
        debounce: debounce,
      );

      scheduler.schedule('c1');
      async.elapse(const Duration(seconds: 119));
      async.flushMicrotasks();
      expect(runs, isEmpty);

      async.elapse(const Duration(seconds: 1));
      async.flushMicrotasks();
      expect(runs, <String>['c1']);
      scheduler.dispose();
    });
  });

  test('a new turn re-schedules instead of running mid-conversation', () {
    fakeAsync((async) {
      final runs = <String>[];
      final scheduler = RecentChatsDigestScheduler(
        run: (id) async => runs.add(id),
        debounce: debounce,
      );

      scheduler.schedule('c1');
      async.elapse(const Duration(seconds: 100));
      scheduler.schedule('c1');
      async.elapse(const Duration(seconds: 100));
      async.flushMicrotasks();
      expect(runs, isEmpty);

      async.elapse(const Duration(seconds: 20));
      async.flushMicrotasks();
      expect(runs, <String>['c1']);
      scheduler.dispose();
    });
  });

  test('flush runs a pending digest immediately and is a no-op otherwise', () {
    fakeAsync((async) {
      final runs = <String>[];
      final scheduler = RecentChatsDigestScheduler(
        run: (id) async => runs.add(id),
        debounce: debounce,
      );

      scheduler.schedule('c1');
      scheduler.flush('c1');
      async.flushMicrotasks();
      expect(runs, <String>['c1']);

      scheduler.flush('c1');
      async.flushMicrotasks();
      expect(runs, <String>['c1']);
      scheduler.dispose();
    });
  });

  test('flushAll processes every pending conversation independently', () {
    fakeAsync((async) {
      final runs = <String>[];
      final scheduler = RecentChatsDigestScheduler(
        run: (id) async {
          if (id == 'broken') throw StateError('provider failed');
          runs.add(id);
        },
        debounce: debounce,
      );

      scheduler.schedule('broken');
      scheduler.schedule('c1');
      scheduler.schedule('c2');
      scheduler.flushAll();
      async.flushMicrotasks();
      expect(runs, <String>['c1', 'c2']);
      scheduler.dispose();
    });
  });

  test('dispose cancels pending work', () {
    fakeAsync((async) {
      final runs = <String>[];
      final scheduler = RecentChatsDigestScheduler(
        run: (id) async => runs.add(id),
        debounce: debounce,
      );

      scheduler.schedule('c1');
      scheduler.dispose();
      async.elapse(debounce * 2);
      async.flushMicrotasks();
      expect(runs, isEmpty);
    });
  });
}
