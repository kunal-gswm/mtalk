import '../calculators/breadth_calculator.dart';
import '../calculators/relative_strength_calculator.dart';
import '../calculators/returns_calculator.dart';
import '../calculators/sector_rotation_calculator.dart';
import '../models/analytics_result.dart';
import '../models/sector_performance.dart';
import '../models/sector_rotation.dart';
import '../validators/analytics_data_validator.dart';

/// Pure-Dart service computing sector performance (explicitly distinguishing
/// official index vs equal-weighted constituents) and RRG-inspired rotation.
class SectorAnalyticsService {
  const SectorAnalyticsService({
    this.validator = const AnalyticsDataValidator(),
    this.returnsCalculator = const ReturnsCalculator(),
    this.rsCalculator = const RelativeStrengthCalculator(),
    this.breadthCalculator = const BreadthCalculator(),
    this.rotationCalculator = const SectorRotationCalculator(),
  });

  final AnalyticsDataValidator validator;
  final ReturnsCalculator returnsCalculator;
  final RelativeStrengthCalculator rsCalculator;
  final BreadthCalculator breadthCalculator;
  final SectorRotationCalculator rotationCalculator;

  SectorPerformanceSnapshot computeSectorPerformance({
    required int sectorId,
    required String sectorCode,
    required String sectorName,
    required String asOfDate,
    required List<int> constituentIds,
    required Map<int, List<PriceObservation>> constituentPriceMap,
    List<PriceObservation>? officialIndexSeries,
    Map<AnalyticsPeriod, AnalyticsValue<double>>? nifty50Returns,
    String version = kAnalyticsVersion,
  }) {
    final sanitizedConstituents = constituentIds.map((id) {
      final raw = constituentPriceMap[id] ?? const [];
      final sanitized = validator.sanitizeSeries(raw, asOfDate: asOfDate);
      return BreadthConstituentInput(
        instrumentId: id,
        sortedObservations: sanitized.observations,
      );
    }).toList();

    final breadth = breadthCalculator.calculate(
      universe: sectorCode,
      asOfDate: asOfDate,
      constituents: sanitizedConstituents,
      version: version,
    );

    // Prefer official sector index when fresh data is available.
    final sanitizedIndex = officialIndexSeries != null
        ? validator.sanitizeSeries(officialIndexSeries, asOfDate: asOfDate)
        : null;
    final hasFreshOfficialIndex =
        sanitizedIndex != null && !sanitizedIndex.hasStaleLatestDate;

    final SectorCalculationMethodology methodology;
    final Map<AnalyticsPeriod, AnalyticsValue<double>> returns;
    String? note;

    if (hasFreshOfficialIndex) {
      methodology = SectorCalculationMethodology.officialIndex;
      returns = returnsCalculator.calculateAllReturns(
        identifier: sectorCode,
        asOfDate: asOfDate,
        sortedObservations: sanitizedIndex.observations,
        version: version,
      );
    } else {
      methodology = SectorCalculationMethodology.equalWeightedConstituents;
      returns = _computeEqualWeightedReturns(
        sectorCode: sectorCode,
        asOfDate: asOfDate,
        constituents: sanitizedConstituents,
        version: version,
      );
      note =
          'Official sector index unavailable for $asOfDate; computed as equal-weighted mean of valid constituent returns.';
    }

    final rsMap = <AnalyticsPeriod, AnalyticsValue<double>>{
      for (final p in RelativeStrengthCalculator.standardPeriods)
        p: rsCalculator.calculateSpread(
          identifier: sectorCode,
          asOfDate: asOfDate,
          period: p,
          instrumentReturn: returns[p]!,
          benchmarkReturn: nifty50Returns?[p],
          benchmarkLabel: 'NIFTY 50',
          version: version,
        ),
    };

    return SectorPerformanceSnapshot(
      sectorId: sectorId,
      sectorCode: sectorCode,
      sectorName: sectorName,
      asOfDate: asOfDate,
      metricVersion: version,
      methodology: methodology,
      returns: returns,
      relativeStrengthVsNifty50: rsMap,
      advancers: breadth.advancers,
      decliners: breadth.decliners,
      unchanged: breadth.unchanged,
      pctAboveSma50: breadth.pctAboveSma50,
      pctAboveSma200: breadth.pctAboveSma200,
      avgVolumeRatio20d:
          null, // Computed at stock level when volume series present.
      coverage: breadth.coverage,
      validity: breadth.coverage.validObservations > 0 || hasFreshOfficialIndex
          ? AnalyticsValidity.valid
          : AnalyticsValidity.missingData,
      note: note,
    );
  }

  SectorRotationSnapshot computeSectorRotation({
    required int sectorId,
    required String sectorCode,
    required String sectorName,
    required String asOfDate,
    required List<PriceObservation>? sectorSeries,
    required List<PriceObservation>? nifty50Series,
    required DataCoverage coverage,
  }) {
    final rsWindow = rotationCalculator.rsLookbackSessions;
    final momWindow = rotationCalculator.momentumLookbackSessions;
    final minRequired = rsWindow + momWindow + 1;

    double? returnAtOffset(
      List<PriceObservation> obs, {
      required int offsetFromEnd,
    }) {
      if (obs.length - offsetFromEnd < rsWindow + 1) return null;
      final endIdx = obs.length - 1 - offsetFromEnd;
      final startIdx = endIdx - rsWindow;
      if (startIdx < 0 || obs[startIdx].close <= 0) return null;
      return roundMetric(
        ((obs[endIdx].close / obs[startIdx].close) - 1.0) * 100.0,
      );
    }

    final secSanitized = sectorSeries != null
        ? validator.sanitizeSeries(sectorSeries, asOfDate: asOfDate)
        : null;
    final benchSanitized = nifty50Series != null
        ? validator.sanitizeSeries(nifty50Series, asOfDate: asOfDate)
        : null;

    final secObs = secSanitized?.observations ?? const <PriceObservation>[];
    final benchObs = benchSanitized?.observations ?? const <PriceObservation>[];

    final secCurr =
        (secSanitized != null &&
            !secSanitized.hasStaleLatestDate &&
            secObs.length >= minRequired)
        ? returnAtOffset(secObs, offsetFromEnd: 0)
        : null;
    final secPrior =
        (secSanitized != null &&
            !secSanitized.hasStaleLatestDate &&
            secObs.length >= minRequired)
        ? returnAtOffset(secObs, offsetFromEnd: momWindow)
        : null;
    final benchCurr =
        (benchSanitized != null &&
            !benchSanitized.hasStaleLatestDate &&
            benchObs.length >= minRequired)
        ? returnAtOffset(benchObs, offsetFromEnd: 0)
        : null;
    final benchPrior =
        (benchSanitized != null &&
            !benchSanitized.hasStaleLatestDate &&
            benchObs.length >= minRequired)
        ? returnAtOffset(benchObs, offsetFromEnd: momWindow)
        : null;

    return rotationCalculator.classify(
      sectorId: sectorId,
      sectorCode: sectorCode,
      sectorName: sectorName,
      asOfDate: asOfDate,
      sectorCurrentReturnPct: secCurr,
      sectorPriorReturnPct: secPrior,
      benchmarkCurrentReturnPct: benchCurr,
      benchmarkPriorReturnPct: benchPrior,
      coverage: coverage,
    );
  }

  Map<AnalyticsPeriod, AnalyticsValue<double>> _computeEqualWeightedReturns({
    required String sectorCode,
    required String asOfDate,
    required List<BreadthConstituentInput> constituents,
    required String version,
  }) {
    final result = <AnalyticsPeriod, AnalyticsValue<double>>{};
    for (final period in AnalyticsPeriod.values) {
      var sum = 0.0;
      var count = 0;
      for (final c in constituents) {
        if (c.isExcluded ||
            c.sortedObservations.isEmpty ||
            c.sortedObservations.last.tradeDate != asOfDate) {
          continue;
        }
        final r = returnsCalculator.calculateReturn(
          identifier: '${c.instrumentId}',
          asOfDate: asOfDate,
          sortedObservations: c.sortedObservations,
          period: period,
          version: version,
        );
        if (r.value != null) {
          sum += r.value!;
          count++;
        }
      }
      result[period] = AnalyticsValue<double>(
        identifier: sectorCode,
        asOfDate: asOfDate,
        period: period.label,
        value: count > 0 ? roundMetric(sum / count) : null,
        coverage: DataCoverage(
          totalConstituents: constituents.length,
          validObservations: count,
          missingPrices: constituents.length - count,
          insufficientHistory: 0,
          excludedInstruments: 0,
        ),
        version: version,
        validity: count > 0
            ? AnalyticsValidity.valid
            : AnalyticsValidity.insufficientHistory,
        note: 'Equal-weighted mean across $count constituent(s).',
      );
    }
    return result;
  }
}
