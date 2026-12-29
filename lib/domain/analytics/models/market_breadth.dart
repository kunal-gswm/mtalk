import 'analytics_result.dart';

/// Descriptive (non-predictive) market participation regime classification.
enum MarketRegimeState {
  broadBullish('Broad bullish participation'),
  narrowBullish('Narrow bullish participation'),
  mixed('Mixed market'),
  broadBearish('Broad bearish participation'),
  narrowBearish('Narrow bearish participation'),
  insufficientData('Insufficient data');

  const MarketRegimeState(this.label);
  final String label;
}

/// Complete breadth snapshot for a market universe (e.g., Nifty 500 or a sector).
class MarketBreadthSnapshot {
  const MarketBreadthSnapshot({
    required this.universe,
    required this.asOfDate,
    required this.metricVersion,
    required this.advancers,
    required this.decliners,
    required this.unchanged,
    required this.advancePct,
    required this.declinePct,
    required this.advanceDeclineRatio,
    required this.advanceDeclineNote,
    required this.pctAboveSma20,
    required this.pctAboveSma50,
    required this.pctAboveSma200,
    required this.new52wHighs,
    required this.new52wLows,
    required this.coverage,
    required this.sma20Coverage,
    required this.sma50Coverage,
    required this.sma200Coverage,
    required this.highLowCoverage,
    required this.validity,
  });

  final String universe;
  final String asOfDate;
  final String metricVersion;
  final int advancers;
  final int decliners;
  final int unchanged;
  final double? advancePct;
  final double? declinePct;

  /// Null when [decliners] == 0 (undefined; see [advanceDeclineNote]).
  final double? advanceDeclineRatio;
  final String? advanceDeclineNote;

  final double? pctAboveSma20;
  final double? pctAboveSma50;
  final double? pctAboveSma200;
  final int new52wHighs;
  final int new52wLows;

  final DataCoverage coverage;
  final DataCoverage sma20Coverage;
  final DataCoverage sma50Coverage;
  final DataCoverage sma200Coverage;
  final DataCoverage highLowCoverage;
  final AnalyticsValidity validity;
}

/// Descriptive market regime classification with supporting rule evidence.
class MarketRegimeSnapshot {
  const MarketRegimeSnapshot({
    required this.asOfDate,
    required this.metricVersion,
    required this.state,
    required this.rationale,
    required this.nifty50AboveSma50,
    required this.nifty500AboveSma50,
    required this.pctAboveSma50,
    required this.pctAboveSma200,
    required this.sectorPositivePct,
    required this.netNewHighs,
    required this.validity,
  });

  final String asOfDate;
  final String metricVersion;
  final MarketRegimeState state;
  final String rationale;
  final bool? nifty50AboveSma50;
  final bool? nifty500AboveSma50;
  final double? pctAboveSma50;
  final double? pctAboveSma200;
  final double? sectorPositivePct;
  final int? netNewHighs;
  final AnalyticsValidity validity;
}
