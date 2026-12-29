import '../models/analytics_result.dart';

/// Computes simple moving averages (SMA 20, 50, 100, 200) over valid
/// chronologically ordered EOD trading sessions.
///
/// Formula: `SMA(n) = Sum(close over last n valid sessions) / n`.
class MovingAverageCalculator {
  const MovingAverageCalculator();

  AnalyticsValue<double> calculateSma({
    required String identifier,
    required String asOfDate,
    required List<PriceObservation> sortedObservations,
    required int window,
    String version = kAnalyticsVersion,
  }) {
    if (window <= 0) {
      return AnalyticsValue<double>(
        identifier: identifier,
        asOfDate: asOfDate,
        period: 'SMA_$window',
        value: null,
        coverage: null,
        version: version,
        validity: AnalyticsValidity.invalidInput,
        note: 'SMA window must be positive.',
      );
    }

    if (sortedObservations.length < window) {
      return AnalyticsValue<double>(
        identifier: identifier,
        asOfDate: asOfDate,
        period: 'SMA_$window',
        value: null,
        coverage: null,
        version: version,
        validity: AnalyticsValidity.insufficientHistory,
        note:
            'Requires $window valid sessions, found ${sortedObservations.length}.',
      );
    }

    final start = sortedObservations.length - window;
    var sum = 0.0;
    for (var i = start; i < sortedObservations.length; i++) {
      final close = sortedObservations[i].close;
      if (!close.isFinite || close <= 0) {
        return AnalyticsValue<double>(
          identifier: identifier,
          asOfDate: asOfDate,
          period: 'SMA_$window',
          value: null,
          coverage: null,
          version: version,
          validity: AnalyticsValidity.invalidInput,
          note: 'Invalid close price inside SMA $window window.',
        );
      }
      sum += close;
    }

    return AnalyticsValue<double>(
      identifier: identifier,
      asOfDate: asOfDate,
      period: 'SMA_$window',
      value: roundMetric(sum / window),
      coverage: null,
      version: version,
      validity: AnalyticsValidity.valid,
    );
  }

  /// Calculates percentage distance from the highest `high` in the last
  /// [lookbackSessions] valid sessions (default 252 = ~52 trading weeks).
  AnalyticsValue<double> calculatePctFromHigh({
    required String identifier,
    required String asOfDate,
    required List<PriceObservation> sortedObservations,
    int lookbackSessions = 252,
    String version = kAnalyticsVersion,
  }) {
    if (sortedObservations.length < lookbackSessions) {
      return AnalyticsValue<double>(
        identifier: identifier,
        asOfDate: asOfDate,
        period: 'HIGH_${lookbackSessions}D',
        value: null,
        coverage: null,
        version: version,
        validity: AnalyticsValidity.insufficientHistory,
        note:
            'Requires $lookbackSessions valid sessions, found ${sortedObservations.length}.',
      );
    }

    final start = sortedObservations.length - lookbackSessions;
    var maxHigh = sortedObservations[start].high;
    for (var i = start + 1; i < sortedObservations.length; i++) {
      if (sortedObservations[i].high > maxHigh) {
        maxHigh = sortedObservations[i].high;
      }
    }

    if (maxHigh <= 0 || !maxHigh.isFinite) {
      return AnalyticsValue<double>(
        identifier: identifier,
        asOfDate: asOfDate,
        period: 'HIGH_${lookbackSessions}D',
        value: null,
        coverage: null,
        version: version,
        validity: AnalyticsValidity.invalidInput,
      );
    }

    final currentClose = sortedObservations.last.close;
    final pct = roundMetric(((currentClose / maxHigh) - 1.0) * 100.0);

    return AnalyticsValue<double>(
      identifier: identifier,
      asOfDate: asOfDate,
      period: 'HIGH_${lookbackSessions}D',
      value: pct,
      coverage: null,
      version: version,
      validity: AnalyticsValidity.valid,
    );
  }
}
