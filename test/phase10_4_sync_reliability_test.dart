import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/core/utils/trading_day_fallback.dart';
import 'package:money_talks/features/settings/presentation/settings_controller.dart';

void main() {
  group('Phase 10.4 — TradingDayFallback', () {
    test('Skips weekends when building candidate trading dates', () {
      // 2026-12-27 is Sunday -> first candidate must be Friday 2026-12-25.
      final candidates = TradingDayFallback.candidateDates(
        startDate: DateTime.utc(2026, 12, 27),
        maxLookbackDays: 3,
      );
      expect(candidates.length, 3);
      expect(candidates[0], DateTime.utc(2026, 12, 25));
      expect(candidates[1], DateTime.utc(2026, 12, 24));
      expect(candidates[2], DateTime.utc(2026, 12, 23));
    });

    test('Steps back ONLY on HTTP 404 and records fallback reason', () async {
      final result = await TradingDayFallback.runWithFallback<String>(
        startDate: DateTime.utc(2026, 12, 29),
        maxLookbackDays: 3,
        action: (date) async {
          if (date.day == 29) {
            throw DioException(
              requestOptions: RequestOptions(path: '/test'),
              response: Response(
                requestOptions: RequestOptions(path: '/test'),
                statusCode: 404,
              ),
            );
          }
          return 'ok-${date.day}';
        },
      );
      expect(result.selectedDate, DateTime.utc(2026, 12, 28));
      expect(result.value, 'ok-28');
      expect(result.attemptedDates.length, 2);
      expect(result.fallbackReason, contains('404'));
    });

    test('Never treats HTTP 403, 429, or 503 as a holiday', () async {
      for (final code in [403, 429, 503]) {
        var calls = 0;
        await expectLater(
          () => TradingDayFallback.runWithFallback<String>(
            startDate: DateTime.utc(2026, 12, 29),
            maxLookbackDays: 4,
            action: (_) async {
              calls++;
              throw DioException(
                requestOptions: RequestOptions(path: '/test'),
                response: Response(
                  requestOptions: RequestOptions(path: '/test'),
                  statusCode: code,
                ),
              );
            },
          ),
          throwsA(isA<DioException>()),
        );
        expect(calls, 1, reason: 'HTTP $code must not step back like 404');
      }
    });
  });

  group('Phase 10.4 — Settings 9-Source Exposure', () {
    test('Exposes all 9 supported data sources in SyncSourceOption', () {
      expect(SyncSourceOption.values.length, 9);
    });
  });
}
