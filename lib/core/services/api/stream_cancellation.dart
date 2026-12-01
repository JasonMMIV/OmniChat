/// Thrown by the L1 retry loop when the backoff sleep is woken by a deliberate
/// cancellation instead of the timer.
///
/// This is the ONLY cancellation signal the transport emits from a backoff
/// wake: returning silently from the `async*` generator would look like a
/// "silent interruption" to the stream classifier, and rethrowing the original
/// 429 would paint a fake rate-limit error bubble after the user pressed Stop.
/// Drivers catch this type and finalize quietly.
///
/// Deliberately dependency-free: `subagent.dart` is a pure-Dart module and must
/// not import the transport (`stream_retry_policy.dart` pulls in dio/http).
class StreamCancelledException implements Exception {
  const StreamCancelledException();

  @override
  String toString() => 'StreamCancelledException: the request was cancelled';
}
