import 'dart:math';

import 'package:dio/dio.dart';

/// Policy for retrying only transient HTTP and transport failures.
class RetryPolicy {
  RetryPolicy({
    this.maxRetries = 3,
    this.initialBackoff = const Duration(milliseconds: 800),
    this.maxBackoff = const Duration(seconds: 12),
    Random? random,
  }) : _random = random ?? Random();

  final int maxRetries;
  final Duration initialBackoff;
  final Duration maxBackoff;
  final Random _random;

  static const Set<int> _retryableStatusCodes = {429, 500, 502, 503, 504};

  /// Returns `true` only for transient failures. Permanent 4xx errors
  /// (400, 401, 403, 404, etc.) and cancellations are never retried.
  bool shouldRetry(DioException error, int attempt) {
    if (attempt >= maxRetries) return false;

    return switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.connectionError => true,
      DioExceptionType.badResponse => _retryableStatusCodes.contains(
        error.response?.statusCode,
      ),
      DioExceptionType.cancel ||
      DioExceptionType.badCertificate ||
      DioExceptionType.transformTimeout ||
      DioExceptionType.unknown => false,
    };
  }

  /// Computes exponential backoff with random jitter for retry [attempt] (0-based).
  Duration backoffFor(int attempt) {
    final multiplier = pow(2, attempt).toDouble();
    final baseMs = (initialBackoff.inMilliseconds * multiplier).round();
    final cappedMs = min(baseMs, maxBackoff.inMilliseconds);
    final jitterMs = cappedMs > 0 ? _random.nextInt(cappedMs ~/ 4 + 1) : 0;
    return Duration(
      milliseconds: min(cappedMs + jitterMs, maxBackoff.inMilliseconds),
    );
  }
}
