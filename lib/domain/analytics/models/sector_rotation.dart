import 'analytics_result.dart';

/// RRG-inspired relative-performance quadrant (descriptive, NOT predictive).
enum SectorRotationState {
  leading('Leading'),
  weakening('Weakening'),
  lagging('Lagging'),
  improving('Improving'),
  insufficientData('Insufficient data');

  const SectorRotationState(this.label);
  final String label;
}

/// Result of classifying a sector relative to Nifty 50 using relative strength
/// and relative momentum.
class SectorRotationSnapshot {
  const SectorRotationSnapshot({
    required this.sectorId,
    required this.sectorCode,
    required this.sectorName,
    required this.asOfDate,
    required this.methodologyVersion,
    required this.state,
    required this.rsSpreadPct,
    required this.rsMomentumPct,
    required this.normalizedRs,
    required this.normalizedMomentum,
    required this.rsLookbackSessions,
    required this.momentumLookbackSessions,
    required this.coverage,
    required this.validity,
    this.note,
  });

  final int sectorId;
  final String sectorCode;
  final String sectorName;
  final String asOfDate;
  final String methodologyVersion;
  final SectorRotationState state;

  /// Raw RS spread vs Nifty 50 (sector return - benchmark return).
  final double? rsSpreadPct;

  /// Change in RS spread over the momentum lookback window.
  final double? rsMomentumPct;

  /// Centered score around 100 (`100 + rsSpreadPct`).
  final double? normalizedRs;

  /// Centered score around 100 (`100 + rsMomentumPct`).
  final double? normalizedMomentum;

  final int rsLookbackSessions;
  final int momentumLookbackSessions;
  final DataCoverage coverage;
  final AnalyticsValidity validity;
  final String? note;
}
