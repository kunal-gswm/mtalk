/// Validity state for any calculated analytics metric.
enum AnalyticsValidity {
  valid,
  insufficientHistory,
  missingBenchmark,
  missingData,
  invalidInput,
  divisionByZero,
  affectedByCorporateAction,
}

/// Standard trading-session lookback windows.
enum AnalyticsPeriod {
  d1('1D', 1),
  w1('1W', 5),
  m1('1M', 21),
  m3('3M', 63),
  m6('6M', 126),
  y1('1Y', 252);

  const AnalyticsPeriod(this.label, this.tradingSessions);
  final String label;
  final int tradingSessions;
}

/// Transparent data-coverage breakdown for universe-level metrics.
class DataCoverage {
  const DataCoverage({
    required this.totalConstituents,
    required this.validObservations,
    required this.missingPrices,
    required this.insufficientHistory,
    required this.excludedInstruments,
  });

  final int totalConstituents;
  final int validObservations;
  final int missingPrices;
  final int insufficientHistory;
  final int excludedInstruments;

  /// Percentage of total constituents that contributed valid observations.
  /// Returns `0.0` when [totalConstituents] is 0.
  double get coveragePct => totalConstituents <= 0
      ? 0.0
      : (validObservations / totalConstituents) * 100.0;
}

/// Pure-Dart immutable EOD observation used by all analytics calculators.
class PriceObservation {
  const PriceObservation({
    required this.tradeDate,
    required this.close,
    required this.high,
    required this.low,
    required this.volume,
    this.deliverablePct,
    this.open,
  });

  final String tradeDate; // ISO YYYY-MM-DD
  final double close;
  final double high;
  final double low;
  final double? open;
  final int volume;
  final double? deliverablePct; // Null when unavailable (never treated as 0).
}

/// Envelope for every computed metric value with provenance and validity.
class AnalyticsValue<T> {
  const AnalyticsValue({
    required this.identifier,
    required this.asOfDate,
    required this.period,
    required this.value,
    required this.coverage,
    required this.version,
    required this.validity,
    this.note,
  });

  final String identifier;
  final String asOfDate; // ISO YYYY-MM-DD
  final String period;
  final T? value;
  final DataCoverage? coverage;
  final String version;
  final AnalyticsValidity validity;
  final String? note;

  bool get isValid => validity == AnalyticsValidity.valid && value != null;
}

/// Consistent rounding helper (4 decimal places by default).
double roundMetric(double value, {int decimals = 4}) {
  var factor = 1.0;
  for (var i = 0; i < decimals; i++) {
    factor *= 10.0;
  }
  return (value * factor).roundToDouble() / factor;
}

/// Current version identifier for Phase 2 analytics formulas.
const String kAnalyticsVersion = 'v2.0';
