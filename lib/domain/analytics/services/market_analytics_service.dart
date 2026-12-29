import '../calculators/breadth_calculator.dart';
import '../calculators/market_regime_calculator.dart';
import '../calculators/moving_average_calculator.dart';
import '../calculators/relative_strength_calculator.dart';
import '../calculators/returns_calculator.dart';
import '../calculators/volume_calculator.dart';
import '../models/analytics_result.dart';
import '../models/market_breadth.dart';
import '../models/stock_metrics_model.dart';
import '../validators/analytics_data_validator.dart';

/// Pure-Dart service computing stock-level metrics, market breadth, and
/// descriptive market regime snapshots from in-memory EOD price series.
class MarketAnalyticsService {
  const MarketAnalyticsService({
    this.validator = const AnalyticsDataValidator(),
    this.returnsCalculator = const ReturnsCalculator(),
    this.maCalculator = const MovingAverageCalculator(),
    this.rsCalculator = const RelativeStrengthCalculator(),
    this.volumeCalculator = const VolumeCalculator(),
    this.breadthCalculator = const BreadthCalculator(),
    this.regimeCalculator = const MarketRegimeCalculator(),
  });

  final AnalyticsDataValidator validator;
  final ReturnsCalculator returnsCalculator;
  final MovingAverageCalculator maCalculator;
  final RelativeStrengthCalculator rsCalculator;
  final VolumeCalculator volumeCalculator;
  final BreadthCalculator breadthCalculator;
  final MarketRegimeCalculator regimeCalculator;

  /// Computes complete stock metrics for a single instrument as of [asOfDate].
  ///
  /// Never labels a stale prior session as [asOfDate]: if the latest valid
  /// observation is older than [asOfDate], returns [AnalyticsValidity.missingData].
  ComputedStockMetrics computeStockMetrics({
    required int instrumentId,
    required String symbol,
    required String asOfDate,
    required List<PriceObservation> rawObservations,
    List<String> corporateActionExDates = const [],
    Map<AnalyticsPeriod, AnalyticsValue<double>>? nifty50Returns,
    Map<AnalyticsPeriod, AnalyticsValue<double>>? sectorIndexReturns,
    String sectorBenchmarkLabel = 'SECTOR',
    String version = kAnalyticsVersion,
  }) {
    final sanitized = validator.sanitizeSeries(
      rawObservations,
      asOfDate: asOfDate,
    );
    final obs = sanitized.observations;

    final windowStart = obs.isEmpty ? asOfDate : obs.first.tradeDate;
    final caDates = validator.corporateActionsInWindow(
      corporateActionExDates,
      startDate: windowStart,
      endDate: asOfDate,
    );

    if (sanitized.hasStaleLatestDate || obs.isEmpty) {
      final missing = AnalyticsValue<double>(
        identifier: symbol,
        asOfDate: asOfDate,
        period: 'STALE',
        value: null,
        coverage: null,
        version: version,
        validity: AnalyticsValidity.missingData,
        note: sanitized.latestDate == null
            ? 'No valid observations on or before $asOfDate.'
            : 'Latest observation is ${sanitized.latestDate}, expected $asOfDate.',
      );
      return ComputedStockMetrics(
        instrumentId: instrumentId,
        symbol: symbol,
        asOfDate: asOfDate,
        metricVersion: version,
        returns: {for (final p in AnalyticsPeriod.values) p: missing},
        sma20: missing,
        sma50: missing,
        sma100: missing,
        sma200: missing,
        rsVsNifty50: {
          for (final p in RelativeStrengthCalculator.standardPeriods)
            p: missing,
        },
        rsVsSector: {
          for (final p in RelativeStrengthCalculator.standardPeriods)
            p: missing,
        },
        averageVolume20d: missing,
        volumeRatio20d: missing,
        deliveryPct: null,
        deliveryPctAvg20d: missing,
        pctFrom52wHigh: missing,
        isUnadjusted: true,
        hasCorporateActionInWindow: caDates.isNotEmpty,
        corporateActionDates: caDates,
        validSessionCount: obs.length,
        validity: AnalyticsValidity.missingData,
      );
    }

    final returns = returnsCalculator.calculateAllReturns(
      identifier: symbol,
      asOfDate: asOfDate,
      sortedObservations: obs,
      version: version,
      corporateActionDates: caDates,
    );

    final sma20 = maCalculator.calculateSma(
      identifier: symbol,
      asOfDate: asOfDate,
      sortedObservations: obs,
      window: 20,
      version: version,
    );
    final sma50 = maCalculator.calculateSma(
      identifier: symbol,
      asOfDate: asOfDate,
      sortedObservations: obs,
      window: 50,
      version: version,
    );
    final sma100 = maCalculator.calculateSma(
      identifier: symbol,
      asOfDate: asOfDate,
      sortedObservations: obs,
      window: 100,
      version: version,
    );
    final sma200 = maCalculator.calculateSma(
      identifier: symbol,
      asOfDate: asOfDate,
      sortedObservations: obs,
      window: 200,
      version: version,
    );

    final rsNifty = <AnalyticsPeriod, AnalyticsValue<double>>{
      for (final p in RelativeStrengthCalculator.standardPeriods)
        p: rsCalculator.calculateSpread(
          identifier: symbol,
          asOfDate: asOfDate,
          period: p,
          instrumentReturn: returns[p]!,
          benchmarkReturn: nifty50Returns?[p],
          benchmarkLabel: 'NIFTY 50',
          version: version,
        ),
    };

    final rsSector = <AnalyticsPeriod, AnalyticsValue<double>>{
      for (final p in RelativeStrengthCalculator.standardPeriods)
        p: rsCalculator.calculateSpread(
          identifier: symbol,
          asOfDate: asOfDate,
          period: p,
          instrumentReturn: returns[p]!,
          benchmarkReturn: sectorIndexReturns?[p],
          benchmarkLabel: sectorBenchmarkLabel,
          version: version,
        ),
    };

    final avgVol = volumeCalculator.averageVolume(
      identifier: symbol,
      asOfDate: asOfDate,
      sortedObservations: obs,
      window: 20,
      version: version,
    );
    final volRatio = volumeCalculator.volumeRatio(
      identifier: symbol,
      asOfDate: asOfDate,
      sortedObservations: obs,
      window: 20,
      version: version,
    );
    final delivAvg = volumeCalculator.averageDeliveryPct(
      identifier: symbol,
      asOfDate: asOfDate,
      sortedObservations: obs,
      window: 20,
      version: version,
    );
    final pctFrom52w = maCalculator.calculatePctFromHigh(
      identifier: symbol,
      asOfDate: asOfDate,
      sortedObservations: obs,
      lookbackSessions: 252,
      version: version,
    );

    return ComputedStockMetrics(
      instrumentId: instrumentId,
      symbol: symbol,
      asOfDate: asOfDate,
      metricVersion: version,
      returns: returns,
      sma20: sma20,
      sma50: sma50,
      sma100: sma100,
      sma200: sma200,
      rsVsNifty50: rsNifty,
      rsVsSector: rsSector,
      averageVolume20d: avgVol,
      volumeRatio20d: volRatio,
      deliveryPct: obs.last.deliverablePct,
      deliveryPctAvg20d: delivAvg,
      pctFrom52wHigh: pctFrom52w,
      isUnadjusted: true,
      hasCorporateActionInWindow: caDates.isNotEmpty,
      corporateActionDates: caDates,
      validSessionCount: obs.length,
      validity: caDates.isNotEmpty
          ? AnalyticsValidity.affectedByCorporateAction
          : AnalyticsValidity.valid,
    );
  }

  /// Computes market breadth for a universe of constituent IDs.
  MarketBreadthSnapshot computeBreadth({
    required String universe,
    required String asOfDate,
    required List<int> constituentIds,
    required Map<int, List<PriceObservation>> priceMap,
    Set<int> excludedIds = const {},
    String version = kAnalyticsVersion,
  }) {
    final inputs = constituentIds.map((id) {
      if (excludedIds.contains(id)) {
        return BreadthConstituentInput(
          instrumentId: id,
          sortedObservations: const [],
          isExcluded: true,
        );
      }
      final raw = priceMap[id] ?? const [];
      final sanitized = validator.sanitizeSeries(raw, asOfDate: asOfDate);
      return BreadthConstituentInput(
        instrumentId: id,
        sortedObservations: sanitized.observations,
      );
    }).toList();

    return breadthCalculator.calculate(
      universe: universe,
      asOfDate: asOfDate,
      constituents: inputs,
      version: version,
    );
  }

  /// Computes a descriptive market regime snapshot.
  MarketRegimeSnapshot computeMarketRegime({
    required String asOfDate,
    required MarketBreadthSnapshot breadth,
    List<PriceObservation>? nifty50Series,
    List<PriceObservation>? nifty500Series,
    double? sectorPositivePct,
    String version = kAnalyticsVersion,
  }) {
    bool? isAboveSma50(List<PriceObservation>? raw) {
      if (raw == null || raw.isEmpty) return null;
      final sanitized = validator.sanitizeSeries(raw, asOfDate: asOfDate);
      if (sanitized.hasStaleLatestDate || sanitized.observations.isEmpty) {
        return null;
      }
      final sma50 = maCalculator.calculateSma(
        identifier: 'INDEX',
        asOfDate: asOfDate,
        sortedObservations: sanitized.observations,
        window: 50,
        version: version,
      );
      if (!sma50.isValid) return null;
      return sanitized.observations.last.close > sma50.value!;
    }

    final netNewHighs = breadth.highLowCoverage.validObservations > 0
        ? breadth.new52wHighs - breadth.new52wLows
        : null;

    return regimeCalculator.classify(
      asOfDate: asOfDate,
      nifty50AboveSma50: isAboveSma50(nifty50Series),
      nifty500AboveSma50: isAboveSma50(nifty500Series),
      pctAboveSma50: breadth.pctAboveSma50,
      pctAboveSma200: breadth.pctAboveSma200,
      sectorPositivePct: sectorPositivePct,
      netNewHighs: netNewHighs,
      version: version,
    );
  }
}
