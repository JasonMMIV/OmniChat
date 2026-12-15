// Per-handler budget for the built-in generate_image tool.
//
// The budget is created once per `buildToolCallHandler` closure, so it covers
// one assistant turn (one agent run). Attempts are reserved *before* the HTTP
// request so parallel tool calls cannot overshoot the cap.

/// Raised when the run has spent its image budget.
class ImageBudgetExceeded implements Exception {
  const ImageBudgetExceeded({required this.successes, required this.attempts});

  final int successes;
  final int attempts;

  @override
  String toString() =>
      'ImageBudgetExceeded(successes: $successes, attempts: $attempts)';
}

class ImageToolBudget {
  ImageToolBudget({this.maxSuccesses = 4, this.maxAttempts = 8});

  final int maxSuccesses;
  final int maxAttempts;

  int _successes = 0;
  int _attempts = 0;
  int _inFlight = 0;

  int get successes => _successes;
  int get attempts => _attempts;
  int get inFlight => _inFlight;

  bool get canStart => _successes < maxSuccesses && _attempts < maxAttempts;

  /// Reserves one attempt synchronously. Fails with [ImageBudgetExceeded] when
  /// the run already used its successes or attempts.
  int reserveAttempt() {
    if (!canStart) {
      throw ImageBudgetExceeded(successes: _successes, attempts: _attempts);
    }
    _attempts++;
    _inFlight++;
    return _attempts;
  }

  void completeSuccess() {
    if (_inFlight > 0) _inFlight--;
    _successes++;
  }

  void completeFailure() {
    if (_inFlight > 0) _inFlight--;
  }
}
