import 'package:dio/dio.dart';

class TradingDayAttemptResult<T> {
  const TradingDayAttemptResult({
    required this.selectedDate,
    required this.value,
    required this.attemptedDates,
    this.fallbackReason,
  });

  final DateTime selectedDate;
  final T value;
  final List<DateTime> attemptedDates;
  final String? fallbackReason;
}

/// Conservative bounded lookback that steps back to the previous weekday
/// **ONLY** when the exchange returns HTTP 404 (not published / holiday).
///
/// Never interprets HTTP 403, 429, 5xx, timeouts, or socket failures as a holiday.
abstract final class TradingDayFallback {
  static List<DateTime> candidateDates({
    required DateTime startDate,
    int maxLookbackDays = 7,
  }) {
    final candidates = <DateTime>[];
    var cursor = DateTime.utc(startDate.year, startDate.month, startDate.day);
    var checked = 0;
    while (candidates.length < maxLookbackDays &&
        checked < maxLookbackDays * 2) {
      if (cursor.weekday != DateTime.saturday &&
          cursor.weekday != DateTime.sunday) {
        candidates.add(cursor);
      }
      cursor = cursor.subtract(const Duration(days: 1));
      checked++;
    }
    return candidates;
  }

  static Future<TradingDayAttemptResult<T>> runWithFallback<T>({
    required DateTime startDate,
    required Future<T> Function(DateTime candidateDate) action,
    int maxLookbackDays = 5,
  }) async {
    final candidates = candidateDates(
      startDate: startDate,
      maxLookbackDays: maxLookbackDays,
    );
    final attempted = <DateTime>[];
    Object? last404;

    for (var i = 0; i < candidates.length; i++) {
      final candidate = candidates[i];
      attempted.add(candidate);
      try {
        final value = await action(candidate);
        return TradingDayAttemptResult<T>(
          selectedDate: candidate,
          value: value,
          attemptedDates: attempted,
          fallbackReason: i == 0
              ? null
              : 'Stepped back $i trading-day candidate(s) after HTTP 404.',
        );
      } on DioException catch (e) {
        if (e.response?.statusCode == 404) {
          last404 = e;
          continue;
        }
        rethrow; // 403, 429, 5xx, timeout, socket errors must NOT be treated as holidays.
      }
    }

    throw last404 ??
        StateError(
          'No published EOD file found within $maxLookbackDays candidates.',
        );
  }
}
