// PR 1 of docs/子代理並行實作計畫.md: `ApiHttpException`, the isolated
// `StreamRetryPolicy`, `Retry-After` parsing, hard-quota detection and the
// run-wide wait budget.
//
// The live retry-loop behaviour (cancellable backoff, budget refusal, hard
// quota) lives in `stream_retry_loop_429_test.dart`.

import 'dart:io';

import 'package:OmniChat/core/services/api/stream_retry_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ApiHttpException', () {
    test('keeps the legacy message / toString shape', () {
      final e = ApiHttpException(429, 'slow down');
      expect(e.message, 'HTTP 429: slow down');
      expect(e.toString(), 'HttpException: HTTP 429: slow down');
      expect(e.uri, isNull);
    });

    test('lower-cases header keys defensively', () {
      final e = ApiHttpException(
        429,
        'x',
        headers: {'Retry-After': '2', 'X-Other': 'y'},
      );
      expect(e.headers['retry-after'], '2');
      expect(e.headers['x-other'], 'y');
      expect(e.headers.containsKey('Retry-After'), isFalse);
    });

    test('extractStatusCode takes the fast path', () {
      expect(extractStatusCode(ApiHttpException(503, 'boom')), 503);
      expect(
        classify(ApiHttpException(429, 'boom')),
        RetryDecision.retryableTransient,
      );
      expect(classify(ApiHttpException(400, 'bad')), RetryDecision.terminal);
    });

    test('isTransientNetworkError stays false (status code wins)', () {
      expect(isTransientNetworkError(ApiHttpException(429, 'boom')), isFalse);
      expect(isTransientNetworkError(ApiHttpException(500, 'boom')), isFalse);
    });

    test('isRetryableStatusCode covers the legacy set', () {
      for (final code in <int>[408, 429, 500, 502, 503, 504]) {
        expect(kRetryableStatusCodes.contains(code), isTrue, reason: '$code');
      }
    });
  });

  group('extractRetryAfterMs', () {
    test('reads retry-after-ms first', () {
      final e = ApiHttpException(
        429,
        'x',
        headers: {'retry-after-ms': '1500', 'retry-after': '9'},
      );
      expect(extractRetryAfterMs(e), 1500);
    });

    test('reads integer seconds', () {
      expect(
        extractRetryAfterMs(
          ApiHttpException(429, 'x', headers: {'retry-after': '3'}),
        ),
        3000,
      );
    });

    test('reads the HTTP-date form', () {
      final now = DateTime.utc(2026, 12, 1, 12);
      final at = now.add(const Duration(seconds: 7));
      final header = HttpDate.format(at);
      expect(
        extractRetryAfterMs(
          ApiHttpException(429, 'x', headers: {'retry-after': header}),
          now: now,
        ),
        7000,
      );
    });

    test('mixed-case headers parse (DioHttpClient lower-cases)', () {
      // The transport lower-cases header keys; ApiHttpException does the same
      // defensively, so a mixed-case source never breaks the lookup.
      final e = ApiHttpException(429, 'x', headers: {'Retry-After': '4'});
      expect(extractRetryAfterMs(e), 4000);
    });

    test('returns null for missing / unparsable values', () {
      expect(extractRetryAfterMs(ApiHttpException(500, 'x')), isNull);
      expect(extractRetryAfterMs(StateError('nope')), isNull);
      expect(
        extractRetryAfterMs(
          ApiHttpException(429, 'x', headers: {'retry-after': 'soon'}),
        ),
        isNull,
      );
    });
  });

  group('isHardQuota429', () {
    test('true for quota-exhaustion keywords', () {
      for (final body in <String>[
        '{"error":{"code":"insufficient_quota"}}',
        'Your credit balance is too low',
        'daily limit reached',
        'You exceeded your current quota',
        'open a billing account',
      ]) {
        expect(
          isHardQuota429(ApiHttpException(429, body)),
          isTrue,
          reason: body,
        );
      }
    });

    test('true when Retry-After exceeds the single-wait ceiling', () {
      expect(
        isHardQuota429(ApiHttpException(429, 'slow'), retryAfterMs: 90000),
        isTrue,
      );
      expect(
        isHardQuota429(ApiHttpException(429, 'slow'), retryAfterMs: 30000),
        isFalse,
      );
    });

    test('false for other status codes and plain 429s', () {
      expect(
        isHardQuota429(ApiHttpException(500, 'insufficient_quota')),
        isFalse,
      );
      expect(
        isHardQuota429(ApiHttpException(429, 'Too many requests')),
        isFalse,
      );
    });
  });

  group('StreamRetryPolicy', () {
    test('standard delegates to StreamRetryConfig (jitter preserved)', () {
      const policy = StreamRetryPolicy.standard;
      expect(policy.maxRetries, StreamRetryConfig.maxRetriesPerMessage);
      expect(policy.max429Retries, StreamRetryConfig.maxRetriesPerMessage);
      expect(policy.respectRetryAfter, isFalse);
      expect(policy.waitBudget, isNull);
      for (final attempt in <int>[0, 1, 2, 3]) {
        final base = StreamRetryConfig.backoffBaseMs;
        final cap = StreamRetryConfig.backoffMaxMs;
        final expected = (base * (1 << attempt)).clamp(base, cap);
        final actual = policy.backoffDelayMs(attempt, rateLimited: false);
        expect(actual, greaterThanOrEqualTo((expected * 0.8).floor()));
        expect(actual, lessThanOrEqualTo((expected * 1.2).ceil()));
      }
    });

    test('standard ignores Retry-After entirely', () {
      const policy = StreamRetryPolicy.standard;
      final withHint = policy.backoffDelayMs(
        0,
        rateLimited: true,
        retryAfterMs: 60000,
      );
      // 429 must use the historical curve too (1s ±20%), never the subagent
      // rate-limit curve (2s→16s).
      expect(withHint, lessThanOrEqualTo(1200));
    });

    test('a long Retry-After is only a hard quota with the hint attached', () {
      final error = ApiHttpException(
        429,
        'slow down',
        headers: const <String, String>{'retry-after': '120'},
      );
      final hint = extractRetryAfterMs(error);
      expect(hint, 120000);
      // `chat_api_service` forwards the hint only when respectRetryAfter is
      // true; without it the body heuristics alone must not go terminal.
      expect(isHardQuota429(error, retryAfterMs: hint), isTrue);
      expect(isHardQuota429(error, retryAfterMs: null), isFalse);
    });

    test('subagent honours Retry-After up to 60 s and caps it', () {
      final policy = StreamRetryPolicy.subagent();
      expect(policy.max429Retries, 6);
      expect(policy.respectRetryAfter, isTrue);
      expect(
        policy.backoffDelayMs(0, rateLimited: true, retryAfterMs: 12000),
        12000,
      );
      expect(
        policy.backoffDelayMs(0, rateLimited: true, retryAfterMs: 600000),
        60000,
      );
      // No hint → the rate-limit curve, not the standard curve.
      expect(policy.backoffDelayMs(0, rateLimited: true), 2000);
      expect(policy.backoffDelayMs(4, rateLimited: true), 16000);
    });

    test('subagent keeps the standard curve for non-429 failures', () {
      final policy = StreamRetryPolicy.subagent();
      final delay = policy.backoffDelayMs(0, rateLimited: false);
      expect(delay, inInclusiveRange(800, 1200));
    });

    test('onRateLimited fires only when the walker reports a 429', () {
      final calls = <int?>[];
      final policy = StreamRetryPolicy.subagent(onRateLimited: calls.add);
      policy.onRateLimited?.call(1500);
      expect(calls, <int?>[1500]);
    });
  });

  group('RateLimitWaitBudget', () {
    test('accumulates across rounds and refuses the overflow', () {
      final budget = RateLimitWaitBudget(maxTotalMs: 120000);
      expect(budget.tryConsume(2000), isTrue);
      expect(budget.tryConsume(16000), isTrue);
      expect(budget.usedMs, 18000);
      expect(budget.tryConsume(100000), isTrue);
      expect(budget.usedMs, 118000);
      // 118000 + 3000 > 120000 → refuse and stay put.
      expect(budget.tryConsume(3000), isFalse);
      expect(budget.usedMs, 118000);
    });

    test('a zero budget always refuses', () {
      final budget = RateLimitWaitBudget(maxTotalMs: 0);
      expect(budget.tryConsume(1), isFalse);
      expect(budget.tryConsume(0), isTrue);
    });
  });

  group('StreamCancelledException', () {
    test('is its own type, not a stream interruption', () {
      const e = StreamCancelledException();
      expect(e, isA<StreamCancelledException>());
      expect(e.toString(), contains('cancelled'));
      // Must not be mistaken for an HTTP failure.
      expect(extractStatusCode(e), isNull);
      expect(classify(e), RetryDecision.terminal);
    });
  });
}
