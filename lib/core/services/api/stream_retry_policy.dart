import 'dart:io';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:http/http.dart' as http;

import 'transient_stream_error.dart';

// Kept for existing importers (`chat_actions`, tests): the exception lives in
// a dependency-free module so the pure-Dart subagent runner can share it.
export 'stream_cancellation.dart';

/// An HTTP failure that keeps the status code, the raw body and the response
/// headers on the exception itself.
///
/// Before this type the transport threw a bare `HttpException('HTTP …')` and
/// the retry classifier had to recover the status code with a regex over the
/// message. `Retry-After` was not reachable at all, so a rate-limited subagent
/// could not honour the provider's backoff hint (docs/子代理並行實作計畫.md
/// PR 1).
///
/// [message] and [toString] are deliberately byte-identical to the legacy
/// `HttpException` shapes: [extractStatusCode] reads `HTTP <code>` out of
/// `message` and `isTransientNetworkError` substring-matches it, so the
/// existing classification (and every downstream UI string) must not change.
class ApiHttpException implements HttpException {
  ApiHttpException(
    this.statusCode,
    this.body, {
    Map<String, String>? headers,
  }) : headers = <String, String>{
         if (headers != null)
           for (final entry in headers.entries)
             entry.key.toLowerCase(): entry.value,
       };

  final int statusCode;
  final String body;

  /// Response headers with lower-cased keys (see [extractRetryAfterMs]).
  final Map<String, String> headers;

  @override
  String get message => 'HTTP $statusCode: $body';

  @override
  Uri? get uri => null;

  @override
  String toString() => 'HttpException: $message';
}

/// Mutable per-run accounting for 429 waits.
///
/// A subagent run may span several rounds; each `Retry-After` sleep must count
/// against ONE cumulative budget. The budget is deliberately mutable and kept
/// outside [StreamRetryPolicy] so the policy object itself stays immutable.
class RateLimitWaitBudget {
  RateLimitWaitBudget({required this.maxTotalMs});

  /// Upper bound over the whole run (subagents: 120 s).
  final int maxTotalMs;

  int _usedMs = 0;

  /// Time already spent sleeping on 429 responses in this run.
  int get usedMs => _usedMs;

  /// Reserve [delayMs] if it still fits; a refusal never accrues.
  bool tryConsume(int delayMs) {
    final next = _usedMs + delayMs;
    if (next > maxTotalMs) return false;
    _usedMs = next;
    return true;
  }
}

/// Immutable L1 retry settings.
///
/// [StreamRetryPolicy.standard] reproduces the historical behaviour exactly
/// (3 retries, 1 s→8 s with jitter delegated to
/// [StreamRetryConfig.computeBackoffDelayMs], `Retry-After` ignored) so the
/// main conversation, Answer Review, AI Team and voice paths are untouched.
/// [StreamRetryPolicy.subagent] is the only place that diverges: transient
/// 429s get a longer budget, `Retry-After` is honoured (clamped to 60 s), and
/// a run-wide [RateLimitWaitBudget] caps the total wait at 120 s.
class StreamRetryPolicy {
  const StreamRetryPolicy({
    this.maxRetries = StreamRetryConfig.maxRetriesPerMessage,
    this.max429Retries = StreamRetryConfig.maxRetriesPerMessage,
    this.rateLimitBackoffBaseMs = 2000,
    this.rateLimitBackoffMaxMs = 16000,
    this.respectRetryAfter = false,
    this.maxRetryAfterMs = 60000,
    this.waitBudget,
    this.onRateLimited,
  });

  /// Default policy — byte-for-byte the pre-PR1 behaviour.
  static const StreamRetryPolicy standard = StreamRetryPolicy();

  /// Subagent policy: honour `Retry-After`, tolerate up to 6 transient 429s
  /// and charge every sleep to [waitBudget] (120 s per run in production).
  factory StreamRetryPolicy.subagent({
    void Function(int? retryAfterMs)? onRateLimited,
    RateLimitWaitBudget? waitBudget,
  }) => StreamRetryPolicy(
    max429Retries: 6,
    rateLimitBackoffBaseMs: 2000,
    rateLimitBackoffMaxMs: 16000,
    respectRetryAfter: true,
    maxRetryAfterMs: 60000,
    waitBudget: waitBudget,
    onRateLimited: onRateLimited,
  );

  /// Retries allowed for a non-429 transient failure.
  final int maxRetries;

  /// Retries allowed for a transient 429 (subagents only).
  final int max429Retries;

  final int rateLimitBackoffBaseMs;
  final int rateLimitBackoffMaxMs;

  /// When false (standard), `Retry-After` is ignored entirely.
  final bool respectRetryAfter;

  /// Ceiling for a single `Retry-After` sleep.
  final int maxRetryAfterMs;

  /// Optional run-wide 429 wait budget (subagents).
  final RateLimitWaitBudget? waitBudget;

  /// Called once per observed 429 so the driver can degrade the provider.
  final void Function(int? retryAfterMs)? onRateLimited;

  int retriesFor({required bool rateLimited}) =>
      rateLimited ? max429Retries : maxRetries;

  /// Delay before the next attempt.
  ///
  /// [StreamRetryPolicy.standard] (`respectRetryAfter: false`) delegates
  /// EVERY failure — 429 included — to
  /// [StreamRetryConfig.computeBackoffDelayMs], so its timing is byte-identical
  /// to the pre-PR1 behaviour (1 s→8 s with jitter). Only the subagent policy
  /// uses the rate-limit curve and, when enabled, takes the larger of the
  /// computed delay and the provider's `Retry-After`, clamped to
  /// [maxRetryAfterMs].
  int backoffDelayMs(
    int attempt, {
    required bool rateLimited,
    int? retryAfterMs,
  }) {
    if (!rateLimited || !respectRetryAfter) {
      return StreamRetryConfig.computeBackoffDelayMs(attempt);
    }
    final base = math.min(
      rateLimitBackoffBaseMs * math.pow(2, attempt.clamp(0, 8)).toInt(),
      rateLimitBackoffMaxMs,
    );
    final hinted = retryAfterMs ?? 0;
    final merged = math.max(base, hinted);
    return merged.clamp(0, maxRetryAfterMs);
  }
}

/// Extract the provider-suggested delay from [error].
///
/// Supports `retry-after-ms` (milliseconds), integer `retry-after` seconds and
/// the HTTP-date form. Header keys are compared case-insensitively (the
/// transport lower-cases them; [ApiHttpException] lower-cases defensively).
int? extractRetryAfterMs(Object error, {DateTime? now}) {
  final headers = _responseHeaders(error);
  if (headers == null || headers.isEmpty) return null;
  final clock = now ?? DateTime.now();

  final msRaw = headers['retry-after-ms'];
  if (msRaw != null) {
    final ms = int.tryParse(msRaw.trim());
    if (ms != null && ms >= 0) return ms;
  }

  final raw = headers['retry-after'];
  if (raw == null) return null;
  final value = raw.trim();
  if (value.isEmpty) return null;
  final seconds = int.tryParse(value);
  if (seconds != null) return seconds < 0 ? null : seconds * 1000;
  try {
    final at = HttpDate.parse(value);
    final diff = at.difference(clock).inMilliseconds;
    return diff < 0 ? 0 : diff;
  } catch (_) {
    return null;
  }
}

/// True when a 429 must terminate immediately instead of sleeping.
///
/// Two shapes are terminal: the provider states the quota is exhausted
/// (`insufficient_quota` / billing / daily limit / "exceeded your current
/// quota") or it asks for a wait longer than [maxRetryAfterMs]. Waiting in
/// either case burns the whole run for nothing.
bool isHardQuota429(
  Object error, {
  int? retryAfterMs,
  int maxRetryAfterMs = 60000,
}) {
  if (extractStatusCode(error) != 429) return false;
  if (retryAfterMs != null && retryAfterMs > maxRetryAfterMs) return true;
  final text = _errorText(error).toLowerCase();
  return _hardQuotaPatterns.any(text.contains);
}

const List<String> _hardQuotaPatterns = <String>[
  'insufficient_quota',
  'credit balance',
  'billing',
  'daily limit',
  'exceeded your current quota',
];

Map<String, String>? _responseHeaders(Object error) {
  if (error is ApiHttpException) return error.headers;
  if (error is DioException) {
    final headers = error.response?.headers;
    if (headers == null) return null;
    final out = <String, String>{};
    headers.forEach((name, values) {
      if (values.isEmpty) return;
      out[name.toLowerCase()] = values.join(',');
    });
    return out;
  }
  return null;
}

String _errorText(Object error) {
  if (error is ApiHttpException) return error.body;
  if (error is DioException) {
    final data = error.response?.data;
    if (data != null) return data.toString();
  }
  return error.toString();
}

/// L1 stream retry policy — ported from AnyBuff (sdk/src/retry-config.ts,
/// sdk/src/error-utils.ts, common/src/util/error.ts).
///
/// L1 retries apply to a single LLM HTTP call (or stream). The retry loop
/// in `ChatApiService.sendMessageStream` reissues the same request on any
/// transient failure; the yielded-flag tracking on
/// [StreamAttemptFlags] only feeds [classifyStreamEndRecovery] so a clean
/// finish after visible output is not mistaken for a silent interruption.
///
/// OmniChat does NOT adopt L2 failover (no backup model switch) or L3 whole-run
/// resume. See docs/STREAM_RETRY_RECOVERY.md for the full design.
class StreamRetryConfig {
  /// Maximum number of retry attempts PER MESSAGE after the initial attempt.
  /// With the value 3, the call may be issued up to 4 times in total
  /// (1 initial + 3 retries). Mirrors AnyBuff `MAX_RETRIES_PER_MESSAGE`.
  static const int maxRetriesPerMessage = 3;

  /// Base delay in milliseconds for the exponential backoff. Mirrors
  /// AnyBuff `RETRY_BACKOFF_BASE_DELAY_MS`.
  static const int backoffBaseMs = 1000;

  /// Cap for the backoff delay. Mirrors AnyBuff `RETRY_BACKOFF_MAX_DELAY_MS`.
  static const int backoffMaxMs = 8000;

  /// Jitter applied to the computed delay (±this fraction). Mirrors
  /// AnyBuff `RETRY_BACKOFF_JITTER_FRACTION`.
  static const double jitterFraction = 0.2;

  /// Compute the delay in milliseconds for the given retry [attempt]
  /// (0-based; attempt=0 is the first retry, i.e. ~1 s).
  ///
  /// Formula: `round(min(baseMs * 2^attempt, maxMs) * (lo + rand * span))`
  /// where `lo = 1 - jitterFraction`, `span = 2 * jitterFraction`. Pass
  /// `jitter: false` only for tests that need deterministic timing.
  static int computeBackoffDelayMs(int attempt, {bool jitter = true}) {
    final clamped = attempt < 0 ? 0 : attempt;
    final base = math.min(
      backoffBaseMs * math.pow(2, clamped).toInt(),
      backoffMaxMs,
    );
    if (!jitter) return base;
    final lo = 1 - jitterFraction;
    final span = 2 * jitterFraction;
    return (base * (lo + math.Random().nextDouble() * span)).round();
  }
}

/// HTTP status codes eligible for L1 retry. Mirrors AnyBuff
/// `RETRYABLE_STATUS_CODES` — excludes 400, 401, 403, 404 (all terminal
/// in OmniChat since we have no failover path) and includes 408/429/5xx.
const Set<int> kRetryableStatusCodes = {408, 429, 500, 502, 503, 504};

/// Decision returned by [classify]. Drives the retry loop in
/// `ChatApiService.sendMessageStream`.
enum RetryDecision {
  /// Network-level (ECONNRESET etc.) or HTTP 408/429/5xx. Caller may retry
  /// the same model after a backoff sleep.
  retryableTransient,

  /// 4xx other than 408/429, auth errors, content-policy rejections, parse
  /// errors, or anything we don't recognise. Caller should surface the
  /// error to the UI immediately.
  terminal,
}

/// Returns `true` if [error] looks like a transient connection-level failure
/// (no HTTP response received). Ported from AnyBuff
/// `isTransientNetworkError` with Dart-idiomatic exception-type matching.
///
/// NOTE: A [http.ClientException] is treated as transient only when it
/// does NOT carry a recoverable HTTP status code. When the message
/// contains `HTTP <code>`, the classifier routes the error through
/// [isRetryableStatusCode] (5xx → retry, 4xx → terminal) instead — the
/// status code is more informative than the catch-all "connection
/// error" semantics of [http.ClientException].
bool isTransientNetworkError(Object error) {
  if (error is SocketException) return true;
  if (error is HandshakeException) return true;
  if (error is http.ClientException) {
    // If a status code can be parsed from the wrapped message, defer
    // to the status-code classifier so 4xx errors stay terminal.
    if (extractStatusCode(error) != null) return false;
    return true;
  }
  if (error is HttpException) {
    // dio wraps some socket-level errors as HttpException; fall back to a
    // substring check on the message.
    final msg = error.message.toLowerCase();
    if (_transientMessagePatterns.any(msg.contains)) return true;
    return false;
  }
  if (error is DioException) {
    switch (error.type) {
      case DioExceptionType.connectionError:
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return true;
      case DioExceptionType.unknown:
        // Some runtimes (notably Bun on certain Linux configs) surface
        // a severed response body as `DioExceptionType.unknown` with a
        // ECONNRESET-like message. Substring sniff as a safety net.
        final msg = (error.message ?? '').toLowerCase();
        if (_transientMessagePatterns.any(msg.contains)) return true;
        return false;
      case DioExceptionType.badResponse:
      case DioExceptionType.cancel:
      case DioExceptionType.badCertificate:
      // Any other terminal type (including `transformTimeout`, added
      // upstream in newer dio releases as a pre-flight response-transform
      // failure) is not a transient connection issue — same terminal
      // semantics as badResponse. `default` keeps this compiling against
      // dio versions with and without that enum value.
      default:
        return false;
    }
  }
  return false;
}

/// Best-effort status-code extraction. Returns `null` for non-HTTP errors
/// or when the status code cannot be located.
int? extractStatusCode(Object error) {
  // Fast path: the transport now carries the code explicitly. The regex
  // fallbacks below stay for legacy `HttpException` / wrapped ClientException
  // shapes (settings-page connection tests, tests that throw bare ones).
  if (error is ApiHttpException) return error.statusCode;
  if (error is DioException && error.response != null) {
    return error.response!.statusCode;
  }
  if (error is http.ClientException) {
    // DioHttpClient wraps the underlying error (often a [HttpException]
    // or a [DioException]) in a [http.ClientException] whose [message]
    // is `e.toString()` of the original. The [HttpException] toString
    // is `'HttpException: HTTP 500: …'`, so a regex can recover the
    // status code. Without this recovery the L1 retry loop would treat
    // every 4xx/5xx as a terminal error and never retry.
    final match = RegExp(r'HTTP\s+(\d{3})').firstMatch(error.message);
    if (match != null) return int.parse(match.group(1)!);
    return null;
  }
  if (error is HttpException) {
    final match = RegExp(r'HTTP\s+(\d{3})').firstMatch(error.message);
    return match != null ? int.parse(match.group(1)!) : null;
  }
  return null;
}

bool isRetryableStatusCode(int? code) =>
    code != null && kRetryableStatusCodes.contains(code);

/// Final classifier used by the retry loop. Returns the decision in one
/// place so the loop body stays short.
RetryDecision classify(Object error) {
  // A [TransientStreamError] wrapping a `silent_interrupt` is by
  // definition transient — the parser detected a clean-but-incomplete
  // stream, not a 4xx error. `isTransientNetworkError` /
  // `extractStatusCode` cannot infer this from the wrapper alone, so
  // route it through the transient path explicitly. A
  // `retries_exhausted` wrapper, on the other hand, is the final
  // terminal signal from the retry loop itself — it must not be
  // reclassified as transient or the loop would never terminate.
  if (error is TransientStreamError) {
    return error.isSilentInterrupt
        ? RetryDecision.retryableTransient
        : RetryDecision.terminal;
  }
  if (isRetryableStatusCode(extractStatusCode(error))) {
    return RetryDecision.retryableTransient;
  }
  if (isTransientNetworkError(error)) {
    return RetryDecision.retryableTransient;
  }
  return RetryDecision.terminal;
}

const _transientMessagePatterns = [
  'socket connection was closed unexpectedly',
  'fetch failed',
  'failed to fetch',
  'network connection was lost',
  'connection reset',
  'connection reset by peer',
  'connection refused',
  'connection closed',
  'broken pipe',
];
