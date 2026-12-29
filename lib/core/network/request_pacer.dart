import 'dart:math';

/// Enforces conservative minimum spacing between sequential HTTP requests.
class RequestPacer {
  RequestPacer({
    required this.minInterval,
    this.jitterMs = 0,
    Random? random,
    DateTime Function()? now,
    Future<void> Function(Duration)? wait,
  }) : _random = random ?? Random(),
       _now = now ?? DateTime.now,
       _wait = wait ?? Future<void>.delayed;

  final Duration minInterval;
  final int jitterMs;
  final Random _random;
  final DateTime Function() _now;
  final Future<void> Function(Duration) _wait;

  DateTime? _lastRequestAt;

  /// Waits if needed so consecutive requests are spaced by at least
  /// [minInterval] plus optional random jitter.
  Future<void> pace() async {
    final now = _now();
    final last = _lastRequestAt;
    if (last != null && minInterval > Duration.zero) {
      final elapsed = now.difference(last);
      final remaining = minInterval - elapsed;
      if (remaining > Duration.zero) {
        final extraJitter = jitterMs > 0
            ? Duration(milliseconds: _random.nextInt(jitterMs + 1))
            : Duration.zero;
        await _wait(remaining + extraJitter);
      }
    }
    _lastRequestAt = _now();
  }
}
