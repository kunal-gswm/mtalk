import '../models/analytics_result.dart';

/// Computes Relative Strength (NOT RSI) as return spread against a benchmark:
/// `Relative Strength = Instrument Return - Benchmark Return`.
class RelativeStrengthCalculator {
  const RelativeStrengthCalculator();

  static const List<AnalyticsPeriod> standardPeriods = [
    AnalyticsPeriod.m1, // 21 sessions
    AnalyticsPeriod.m3, // 63 sessions
    AnalyticsPeriod.m6, // 126 sessions
  ];

  AnalyticsValue<double> calculateSpread({
    required String identifier,
    required String asOfDate,
    required AnalyticsPeriod period,
    required AnalyticsValue<double> instrumentReturn,
    required AnalyticsValue<double>? benchmarkReturn,
    String benchmarkLabel = 'NIFTY 50',
    String version = kAnalyticsVersion,
  }) {
    if (benchmarkReturn == null || benchmarkReturn.value == null) {
      return AnalyticsValue<double>(
        identifier: identifier,
        asOfDate: asOfDate,
        period: 'RS_${period.label}_VS_$benchmarkLabel',
        value: null,
        coverage: null,
        version: version,
        validity: AnalyticsValidity.missingBenchmark,
        note: 'Missing $benchmarkLabel return for ${period.label}.',
      );
    }

    if (instrumentReturn.value == null) {
      return AnalyticsValue<double>(
        identifier: identifier,
        asOfDate: asOfDate,
        period: 'RS_${period.label}_VS_$benchmarkLabel',
        value: null,
        coverage: null,
        version: version,
        validity: instrumentReturn.validity,
        note: instrumentReturn.note,
      );
    }

    final spread = roundMetric(
      instrumentReturn.value! - benchmarkReturn.value!,
    );
    final validity =
        (instrumentReturn.validity ==
                AnalyticsValidity.affectedByCorporateAction ||
            benchmarkReturn.validity ==
                AnalyticsValidity.affectedByCorporateAction)
        ? AnalyticsValidity.affectedByCorporateAction
        : AnalyticsValidity.valid;

    return AnalyticsValue<double>(
      identifier: identifier,
      asOfDate: asOfDate,
      period: 'RS_${period.label}_VS_$benchmarkLabel',
      value: spread,
      coverage: null,
      version: version,
      validity: validity,
      note: 'Relative strength spread vs $benchmarkLabel (not RSI).',
    );
  }
}
