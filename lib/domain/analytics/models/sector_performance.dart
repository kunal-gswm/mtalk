import 'analytics_result.dart';

/// Explicitly distinguishes how a sector's return series was derived.
enum SectorCalculationMethodology {
  officialIndex('OFFICIAL_INDEX'),
  equalWeightedConstituents('EQUAL_WEIGHTED_CONSTITUENTS'),
  marketCapWeightedConstituents('MARKET_CAP_WEIGHTED_CONSTITUENTS');

  const SectorCalculationMethodology(this.label);
  final String label;
}

/// Aggregated sector performance and internal breadth snapshot.
class SectorPerformanceSnapshot {
  const SectorPerformanceSnapshot({
    required this.sectorId,
    required this.sectorCode,
    required this.sectorName,
    required this.asOfDate,
    required this.metricVersion,
    required this.methodology,
    required this.returns,
    required this.relativeStrengthVsNifty50,
    required this.advancers,
    required this.decliners,
    required this.unchanged,
    required this.pctAboveSma50,
    required this.pctAboveSma200,
    required this.avgVolumeRatio20d,
    required this.coverage,
    required this.validity,
    this.note,
  });

  final int sectorId;
  final String sectorCode;
  final String sectorName;
  final String asOfDate;
  final String metricVersion;
  final SectorCalculationMethodology methodology;

  final Map<AnalyticsPeriod, AnalyticsValue<double>> returns;
  final Map<AnalyticsPeriod, AnalyticsValue<double>> relativeStrengthVsNifty50;

  final int advancers;
  final int decliners;
  final int unchanged;
  final double? pctAboveSma50;
  final double? pctAboveSma200;
  final double? avgVolumeRatio20d;
  final DataCoverage coverage;
  final AnalyticsValidity validity;
  final String? note;
}
