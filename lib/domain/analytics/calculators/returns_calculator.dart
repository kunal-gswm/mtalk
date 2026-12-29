import '../models/analytics_result.dart';

/// Computes trading-session returns from chronologically ordered valid EOD closes.
///
/// Convention:
/// - `current = observations.last` (index `len - 1`)
/// - `previous = observations[len - 1 - period.tradingSessions]`
/// - Requires at least `period.tradingSessions + 1` valid observations.
/// - Formula: `((currentClose / previousClose) - 1) * 100`.
class ReturnsCalculator {
  const ReturnsCalculator();

  AnalyticsValue<double> calculateReturn({
    required String identifier,
    required String asOfDate,
    required List<PriceObservation> sortedObservations,
    required AnalyticsPeriod period,
    String version = kAnalyticsVersion,
    List<String> corporateActionDates = const [],
  }) {
    final sessions = period.tradingSessions;
    final requiredCount = sessions + 1;

    if (sortedObservations.isEmpty) {
      return AnalyticsValue<double>(
        identifier: identifier,
        asOfDate: asOfDate,
        period: period.label,
        value: null,
        coverage: null,
        version: version,
        validity: AnalyticsValidity.missingData,
        note: 'No valid observations available.',
      );
    }

    if (sortedObservations.length < requiredCount) {
      return AnalyticsValue<double>(
        identifier: identifier,
        asOfDate: asOfDate,
        period: period.label,
        value: null,
        coverage: null,
        version: version,
        validity: AnalyticsValidity.insufficientHistory,
        note:
            'Requires $requiredCount valid sessions, found ${sortedObservations.length}.',
      );
    }

    final current = sortedObservations.last;
    final previous =
        sortedObservations[sortedObservations.length - 1 - sessions];

    if (previous.close <= 0 ||
        !previous.close.isFinite ||
        !current.close.isFinite) {
      return AnalyticsValue<double>(
        identifier: identifier,
        asOfDate: asOfDate,
        period: period.label,
        value: null,
        coverage: null,
        version: version,
        validity: AnalyticsValidity.invalidInput,
        note: 'Non-positive or non-finite price in lookback window.',
      );
    }

    final ret = roundMetric(((current.close / previous.close) - 1.0) * 100.0);
    final affected = corporateActionDates.any(
      (d) =>
          d.compareTo(previous.tradeDate) > 0 &&
          d.compareTo(current.tradeDate) <= 0,
    );

    return AnalyticsValue<double>(
      identifier: identifier,
      asOfDate: asOfDate,
      period: period.label,
      value: ret,
      coverage: null,
      version: version,
      validity: affected
          ? AnalyticsValidity.affectedByCorporateAction
          : AnalyticsValidity.valid,
      note: affected
          ? 'Unadjusted return; corporate action occurred within window.'
          : 'Unadjusted trading-session return (${previous.tradeDate} -> ${current.tradeDate}).',
    );
  }

  /// Calculates all standard Phase 2 return windows (1D, 1W, 1M, 3M, 6M, 1Y).
  Map<AnalyticsPeriod, AnalyticsValue<double>> calculateAllReturns({
    required String identifier,
    required String asOfDate,
    required List<PriceObservation> sortedObservations,
    String version = kAnalyticsVersion,
    List<String> corporateActionDates = const [],
  }) {
    return {
      for (final period in AnalyticsPeriod.values)
        period: calculateReturn(
          identifier: identifier,
          asOfDate: asOfDate,
          sortedObservations: sortedObservations,
          period: period,
          version: version,
          corporateActionDates: corporateActionDates,
        ),
    };
  }
}
