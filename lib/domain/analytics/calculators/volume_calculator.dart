import '../models/analytics_result.dart';

/// Computes volume ratios and average deliverable percentage without treating
/// missing delivery values as zero.
class VolumeCalculator {
  const VolumeCalculator();

  AnalyticsValue<double> averageVolume({
    required String identifier,
    required String asOfDate,
    required List<PriceObservation> sortedObservations,
    int window = 20,
    String version = kAnalyticsVersion,
  }) {
    if (sortedObservations.length < window) {
      return AnalyticsValue<double>(
        identifier: identifier,
        asOfDate: asOfDate,
        period: 'AVG_VOL_$window',
        value: null,
        coverage: null,
        version: version,
        validity: AnalyticsValidity.insufficientHistory,
        note:
            'Requires $window valid sessions, found ${sortedObservations.length}.',
      );
    }

    final start = sortedObservations.length - window;
    var sum = 0;
    for (var i = start; i < sortedObservations.length; i++) {
      final vol = sortedObservations[i].volume;
      if (vol < 0) {
        return AnalyticsValue<double>(
          identifier: identifier,
          asOfDate: asOfDate,
          period: 'AVG_VOL_$window',
          value: null,
          coverage: null,
          version: version,
          validity: AnalyticsValidity.invalidInput,
        );
      }
      sum += vol;
    }

    return AnalyticsValue<double>(
      identifier: identifier,
      asOfDate: asOfDate,
      period: 'AVG_VOL_$window',
      value: roundMetric(sum / window, decimals: 2),
      coverage: null,
      version: version,
      validity: AnalyticsValidity.valid,
    );
  }

  /// `Volume Ratio = Current Volume / Average Volume (20 sessions)`.
  /// Returns [AnalyticsValidity.divisionByZero] when average volume is 0.
  AnalyticsValue<double> volumeRatio({
    required String identifier,
    required String asOfDate,
    required List<PriceObservation> sortedObservations,
    int window = 20,
    String version = kAnalyticsVersion,
  }) {
    final avg = averageVolume(
      identifier: identifier,
      asOfDate: asOfDate,
      sortedObservations: sortedObservations,
      window: window,
      version: version,
    );

    if (!avg.isValid) {
      return AnalyticsValue<double>(
        identifier: identifier,
        asOfDate: asOfDate,
        period: 'VOL_RATIO_$window',
        value: null,
        coverage: null,
        version: version,
        validity: avg.validity,
        note: avg.note,
      );
    }

    if (avg.value == 0) {
      return AnalyticsValue<double>(
        identifier: identifier,
        asOfDate: asOfDate,
        period: 'VOL_RATIO_$window',
        value: null,
        coverage: null,
        version: version,
        validity: AnalyticsValidity.divisionByZero,
        note: 'Average volume over $window sessions is zero.',
      );
    }

    final currentVol = sortedObservations.last.volume;
    return AnalyticsValue<double>(
      identifier: identifier,
      asOfDate: asOfDate,
      period: 'VOL_RATIO_$window',
      value: roundMetric(currentVol / avg.value!),
      coverage: null,
      version: version,
      validity: AnalyticsValidity.valid,
    );
  }

  /// Averages only **non-null** delivery percentages across the last [window]
  /// valid sessions. Never substitutes missing delivery data with zero.
  AnalyticsValue<double> averageDeliveryPct({
    required String identifier,
    required String asOfDate,
    required List<PriceObservation> sortedObservations,
    int window = 20,
    String version = kAnalyticsVersion,
  }) {
    if (sortedObservations.isEmpty) {
      return AnalyticsValue<double>(
        identifier: identifier,
        asOfDate: asOfDate,
        period: 'DELIV_AVG_$window',
        value: null,
        coverage: null,
        version: version,
        validity: AnalyticsValidity.missingData,
      );
    }

    final start = sortedObservations.length > window
        ? sortedObservations.length - window
        : 0;
    var sum = 0.0;
    var count = 0;

    for (var i = start; i < sortedObservations.length; i++) {
      final deliv = sortedObservations[i].deliverablePct;
      if (deliv != null && deliv.isFinite && deliv >= 0 && deliv <= 100) {
        sum += deliv;
        count++;
      }
    }

    if (count == 0) {
      return AnalyticsValue<double>(
        identifier: identifier,
        asOfDate: asOfDate,
        period: 'DELIV_AVG_$window',
        value: null,
        coverage: null,
        version: version,
        validity: AnalyticsValidity.missingData,
        note: 'No non-null delivery observations in lookback window.',
      );
    }

    return AnalyticsValue<double>(
      identifier: identifier,
      asOfDate: asOfDate,
      period: 'DELIV_AVG_$window',
      value: roundMetric(sum / count),
      coverage: null,
      version: version,
      validity: AnalyticsValidity.valid,
      note: 'Computed over $count valid delivery session(s).',
    );
  }
}
