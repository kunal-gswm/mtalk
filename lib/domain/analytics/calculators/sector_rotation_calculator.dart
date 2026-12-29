import '../models/analytics_result.dart';
import '../models/sector_rotation.dart';

/// Deterministic RRG-inspired relative-performance quadrant classifier.
///
/// Methodology (`rrg_spread_v1`):
/// - `rsSpreadPct = sectorReturn(rsLookback) - nifty50Return(rsLookback)`
///   (default `rsLookback = 63` trading sessions ≈ 3M)
/// - `rsPriorSpreadPct = sectorReturnPrior(rsLookback) - nifty50ReturnPrior(rsLookback)`
///   evaluated `momentumLookback` sessions earlier (default `21` ≈ 1M)
/// - `rsMomentumPct = rsSpreadPct - rsPriorSpreadPct`
/// - Centered scores: `normalizedRs = 100 + rsSpreadPct`,
///   `normalizedMomentum = 100 + rsMomentumPct`
/// - Quadrants (threshold = `100.0`, i.e., `0.0` spread/momentum):
///   - `rs >= 0 && momentum >= 0` → `Leading`
///   - `rs >= 0 && momentum < 0`  → `Weakening`
///   - `rs < 0  && momentum < 0`  → `Lagging`
///   - `rs < 0  && momentum >= 0` → `Improving`
///
/// **Disclaimer:** Descriptive relative-performance classification only.
/// Does NOT predict future returns.
class SectorRotationCalculator {
  const SectorRotationCalculator({
    this.rsLookbackSessions = 63,
    this.momentumLookbackSessions = 21,
    this.minCoveragePct = 60.0,
  });

  static const String methodologyVersion = 'rrg_spread_v1';

  final int rsLookbackSessions;
  final int momentumLookbackSessions;
  final double minCoveragePct;

  SectorRotationSnapshot classify({
    required int sectorId,
    required String sectorCode,
    required String sectorName,
    required String asOfDate,
    required double? sectorCurrentReturnPct,
    required double? sectorPriorReturnPct,
    required double? benchmarkCurrentReturnPct,
    required double? benchmarkPriorReturnPct,
    required DataCoverage coverage,
  }) {
    if (coverage.coveragePct < minCoveragePct) {
      return SectorRotationSnapshot(
        sectorId: sectorId,
        sectorCode: sectorCode,
        sectorName: sectorName,
        asOfDate: asOfDate,
        methodologyVersion: methodologyVersion,
        state: SectorRotationState.insufficientData,
        rsSpreadPct: null,
        rsMomentumPct: null,
        normalizedRs: null,
        normalizedMomentum: null,
        rsLookbackSessions: rsLookbackSessions,
        momentumLookbackSessions: momentumLookbackSessions,
        coverage: coverage,
        validity: AnalyticsValidity.insufficientHistory,
        note:
            'Coverage ${coverage.coveragePct.toStringAsFixed(1)}% is below minimum ${minCoveragePct.toStringAsFixed(1)}%.',
      );
    }

    if (sectorCurrentReturnPct == null ||
        sectorPriorReturnPct == null ||
        benchmarkCurrentReturnPct == null ||
        benchmarkPriorReturnPct == null) {
      return SectorRotationSnapshot(
        sectorId: sectorId,
        sectorCode: sectorCode,
        sectorName: sectorName,
        asOfDate: asOfDate,
        methodologyVersion: methodologyVersion,
        state: SectorRotationState.insufficientData,
        rsSpreadPct: null,
        rsMomentumPct: null,
        normalizedRs: null,
        normalizedMomentum: null,
        rsLookbackSessions: rsLookbackSessions,
        momentumLookbackSessions: momentumLookbackSessions,
        coverage: coverage,
        validity: AnalyticsValidity.missingBenchmark,
        note:
            'Missing current or prior sector/benchmark return for rotation classification.',
      );
    }

    final rsSpread = roundMetric(
      sectorCurrentReturnPct - benchmarkCurrentReturnPct,
    );
    final priorSpread = roundMetric(
      sectorPriorReturnPct - benchmarkPriorReturnPct,
    );
    final rsMomentum = roundMetric(rsSpread - priorSpread);

    final state = switch ((rsSpread >= 0, rsMomentum >= 0)) {
      (true, true) => SectorRotationState.leading,
      (true, false) => SectorRotationState.weakening,
      (false, false) => SectorRotationState.lagging,
      (false, true) => SectorRotationState.improving,
    };

    return SectorRotationSnapshot(
      sectorId: sectorId,
      sectorCode: sectorCode,
      sectorName: sectorName,
      asOfDate: asOfDate,
      methodologyVersion: methodologyVersion,
      state: state,
      rsSpreadPct: rsSpread,
      rsMomentumPct: rsMomentum,
      normalizedRs: roundMetric(100.0 + rsSpread),
      normalizedMomentum: roundMetric(100.0 + rsMomentum),
      rsLookbackSessions: rsLookbackSessions,
      momentumLookbackSessions: momentumLookbackSessions,
      coverage: coverage,
      validity: AnalyticsValidity.valid,
      note: 'Relative-performance classification only (not predictive).',
    );
  }
}
