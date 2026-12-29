import '../../../data/repositories/analytics_repository.dart';
import '../calculators/returns_calculator.dart';
import '../models/analytics_result.dart';
import '../models/market_breadth.dart';
import '../models/sector_performance.dart';
import '../models/sector_rotation.dart';
import '../models/stock_metrics_model.dart';
import '../validators/analytics_data_validator.dart';
import 'market_analytics_service.dart';
import 'sector_analytics_service.dart';

/// Input definition for a sector universe processed by [AnalyticsOrchestrator].
class SectorUniverseInput {
  const SectorUniverseInput({
    required this.sectorId,
    required this.sectorCode,
    required this.sectorName,
    required this.constituentIds,
    this.officialIndexInstrumentId,
  });

  final int sectorId;
  final String sectorCode;
  final String sectorName;
  final List<int> constituentIds;
  final int? officialIndexInstrumentId;
}

/// Complete reproducible output of a single Phase 2 analytics run.
class AnalyticsRunResult {
  const AnalyticsRunResult({
    required this.asOfDate,
    required this.metricVersion,
    required this.stockMetrics,
    required this.marketBreadth,
    required this.marketRegime,
    required this.sectorPerformance,
    required this.sectorRotations,
  });

  final String asOfDate;
  final String metricVersion;
  final List<ComputedStockMetrics> stockMetrics;
  final MarketBreadthSnapshot marketBreadth;
  final MarketRegimeSnapshot marketRegime;
  final List<SectorPerformanceSnapshot> sectorPerformance;
  final List<SectorRotationSnapshot> sectorRotations;
}

/// Coordinates batched SQLite reads, deterministic in-memory calculations,
/// and idempotent transactional writes into `stock_metrics`, `sector_metrics`,
/// and `market_metrics`.
class AnalyticsOrchestrator {
  AnalyticsOrchestrator({
    required this.repository,
    this.marketService = const MarketAnalyticsService(),
    this.sectorService = const SectorAnalyticsService(),
    this.validator = const AnalyticsDataValidator(),
    this.returnsCalculator = const ReturnsCalculator(),
    DateTime Function()? now,
  }) : _now = now ?? (() => DateTime.now().toUtc());

  final AnalyticsRepository repository;
  final MarketAnalyticsService marketService;
  final SectorAnalyticsService sectorService;
  final AnalyticsDataValidator validator;
  final ReturnsCalculator returnsCalculator;
  final DateTime Function() _now;

  Future<AnalyticsRunResult> runForUniverse({
    required String universeName,
    required String asOfDate,
    required Map<int, String> instrumentSymbols,
    List<SectorUniverseInput> sectors = const [],
    int? nifty50InstrumentId,
    int? nifty500InstrumentId,
    String source = 'analytics_engine',
    String version = kAnalyticsVersion,
  }) async {
    final allIds = <int>{
      ...instrumentSymbols.keys,
      ?nifty50InstrumentId,
      ?nifty500InstrumentId,
      for (final s in sectors) ...[
        ...s.constituentIds,
        if (s.officialIndexInstrumentId != null) s.officialIndexInstrumentId!,
      ],
    }.toList();

    final priceMap = await repository.loadPriceSeriesBatch(
      instrumentIds: allIds,
      asOfDate: asOfDate,
    );
    final caMap = await repository.loadCorporateActionDatesBatch(
      instrumentIds: instrumentSymbols.keys.toList(),
      asOfDate: asOfDate,
    );

    final nifty50Raw = nifty50InstrumentId != null
        ? priceMap[nifty50InstrumentId]
        : null;
    final nifty50Sanitized = nifty50Raw != null
        ? validator.sanitizeSeries(nifty50Raw, asOfDate: asOfDate)
        : null;
    final nifty50Returns =
        (nifty50Sanitized != null && !nifty50Sanitized.hasStaleLatestDate)
        ? returnsCalculator.calculateAllReturns(
            identifier: 'NIFTY 50',
            asOfDate: asOfDate,
            sortedObservations: nifty50Sanitized.observations,
            version: version,
          )
        : null;

    // 1. Compute stock metrics.
    final stockMetrics = <ComputedStockMetrics>[];
    for (final entry in instrumentSymbols.entries) {
      stockMetrics.add(
        marketService.computeStockMetrics(
          instrumentId: entry.key,
          symbol: entry.value,
          asOfDate: asOfDate,
          rawObservations: priceMap[entry.key] ?? const [],
          corporateActionExDates: caMap[entry.key] ?? const [],
          nifty50Returns: nifty50Returns,
          version: version,
        ),
      );
    }

    // 2. Compute market breadth.
    final breadth = marketService.computeBreadth(
      universe: universeName,
      asOfDate: asOfDate,
      constituentIds: instrumentSymbols.keys.toList(),
      priceMap: priceMap,
      version: version,
    );

    // 3. Compute sector performance & rotation.
    final sectorPerfs = <SectorPerformanceSnapshot>[];
    final sectorRotations = <SectorRotationSnapshot>[];
    var sectorsPositive = 0;
    var sectorsWithReturn = 0;

    for (final s in sectors) {
      final indexSeries = s.officialIndexInstrumentId != null
          ? priceMap[s.officialIndexInstrumentId!]
          : null;
      final perf = sectorService.computeSectorPerformance(
        sectorId: s.sectorId,
        sectorCode: s.sectorCode,
        sectorName: s.sectorName,
        asOfDate: asOfDate,
        constituentIds: s.constituentIds,
        constituentPriceMap: priceMap,
        officialIndexSeries: indexSeries,
        nifty50Returns: nifty50Returns,
        version: version,
      );
      sectorPerfs.add(perf);

      final m1 = perf.returns[AnalyticsPeriod.m1]?.value;
      if (m1 != null) {
        sectorsWithReturn++;
        if (m1 > 0) sectorsPositive++;
      }

      sectorRotations.add(
        sectorService.computeSectorRotation(
          sectorId: s.sectorId,
          sectorCode: s.sectorCode,
          sectorName: s.sectorName,
          asOfDate: asOfDate,
          sectorSeries: indexSeries,
          nifty50Series: nifty50Raw,
          coverage: perf.coverage,
        ),
      );
    }

    final sectorPositivePct = sectorsWithReturn > 0
        ? roundMetric((sectorsPositive / sectorsWithReturn) * 100.0)
        : null;

    // 4. Compute descriptive market regime.
    final regime = marketService.computeMarketRegime(
      asOfDate: asOfDate,
      breadth: breadth,
      nifty50Series: nifty50Raw,
      nifty500Series: nifty500InstrumentId != null
          ? priceMap[nifty500InstrumentId]
          : null,
      sectorPositivePct: sectorPositivePct,
      version: version,
    );

    // 5. Persist idempotently in Drift (never overwrites raw daily_prices).
    final computedAt = _now();
    await repository.saveStockMetricsBatch(
      metrics: stockMetrics,
      source: source,
      computedAt: computedAt,
    );
    await repository.saveSectorMetricsBatch(
      sectors: sectorPerfs,
      source: source,
      computedAt: computedAt,
    );
    await repository.saveMarketMetrics(
      breadth: breadth,
      source: source,
      computedAt: computedAt,
    );

    return AnalyticsRunResult(
      asOfDate: asOfDate,
      metricVersion: version,
      stockMetrics: stockMetrics,
      marketBreadth: breadth,
      marketRegime: regime,
      sectorPerformance: sectorPerfs,
      sectorRotations: sectorRotations,
    );
  }
}
