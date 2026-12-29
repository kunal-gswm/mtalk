import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../domain/analytics/models/analytics_result.dart';
import '../../domain/analytics/models/market_breadth.dart';
import '../../domain/analytics/models/sector_performance.dart';
import '../../domain/analytics/models/sector_rotation.dart';
import '../../domain/analytics/services/market_analytics_service.dart';
import '../../domain/analytics/services/sector_analytics_service.dart';
import 'analytics_repository.dart';

/// Compact view model for a benchmark or sector index on Market Overview.
class IndexSummaryItem {
  const IndexSummaryItem({
    required this.instrumentId,
    required this.symbol,
    required this.name,
    this.asOfDate,
    this.latestClose,
    this.return1dPct,
    this.return1wPct,
    this.return1mPct,
    this.return3mPct,
  });

  final int instrumentId;
  final String symbol;
  final String name;
  final String? asOfDate;
  final double? latestClose;
  final double? return1dPct;
  final double? return1wPct;
  final double? return1mPct;
  final double? return3mPct;
}

/// Participation summary derived strictly from computed sector snapshots.
class MarketParticipationSummary {
  const MarketParticipationSummary({
    required this.totalSectorsWithData,
    required this.outperformingSectors,
    required this.underperformingSectors,
    this.strongestSectorName,
    this.strongestSectorReturnPct,
    this.weakestSectorName,
    this.weakestSectorReturnPct,
  });

  final int totalSectorsWithData;
  final int outperformingSectors;
  final int underperformingSectors;
  final String? strongestSectorName;
  final double? strongestSectorReturnPct;
  final String? weakestSectorName;
  final double? weakestSectorReturnPct;
}

/// Complete read model for the Market Overview screen.
class MarketOverviewData {
  const MarketOverviewData({
    required this.latestTradeDate,
    required this.lastSuccessfulSyncAt,
    required this.isStale,
    required this.indices,
    required this.breadth,
    required this.regime,
    required this.participation,
    required this.totalStoredInstruments,
    required this.totalStoredPrices,
    required this.hasAnyData,
  });

  final String? latestTradeDate;
  final DateTime? lastSuccessfulSyncAt;
  final bool isStale;
  final List<IndexSummaryItem> indices;
  final MarketBreadthSnapshot? breadth;
  final MarketRegimeSnapshot? regime;
  final MarketParticipationSummary? participation;
  final int totalStoredInstruments;
  final int totalStoredPrices;
  final bool hasAnyData;
}

/// Read model for a sector row on the Sector Intelligence leaderboard.
class SectorSummaryItem {
  const SectorSummaryItem({
    required this.performance,
    required this.rotation,
    required this.constituentCount,
  });

  final SectorPerformanceSnapshot performance;
  final SectorRotationSnapshot rotation;
  final int constituentCount;
}

/// Stock constituent row displayed inside Sector Detail.
class SectorConstituentItem {
  const SectorConstituentItem({
    required this.instrumentId,
    required this.symbol,
    required this.companyName,
    this.latestClose,
    this.return1dPct,
    this.return1mPct,
    this.return3mPct,
    this.rs3mVsNifty,
    this.volumeRatio20d,
    this.deliveryPct,
    this.hasCorporateActionFlag = false,
  });

  final int instrumentId;
  final String symbol;
  final String companyName;
  final double? latestClose;
  final double? return1dPct;
  final double? return1mPct;
  final double? return3mPct;
  final double? rs3mVsNifty;
  final double? volumeRatio20d;
  final double? deliveryPct;
  final bool hasCorporateActionFlag;
}

/// Complete read model for the Sector Detail screen.
class SectorDetailData {
  const SectorDetailData({
    required this.summary,
    required this.constituents,
    required this.priceSeries,
    required this.benchmarkSeries,
    required this.sourceLabel,
  });

  final SectorSummaryItem summary;
  final List<SectorConstituentItem> constituents;
  final List<PriceObservation> priceSeries;
  final List<PriceObservation> benchmarkSeries;
  final String sourceLabel;
}

/// SQLite-backed read repository supplying Market Overview, Sector Intelligence,
/// and Sector Detail screens using real stored data and existing analytics services.
class IntelligenceRepository {
  IntelligenceRepository(
    this._db, {
    AnalyticsRepository? analyticsRepository,
    this.marketService = const MarketAnalyticsService(),
    this.sectorService = const SectorAnalyticsService(),
  }) : _analyticsRepo = analyticsRepository ?? AnalyticsRepository(_db);

  final AppDatabase _db;
  final AnalyticsRepository _analyticsRepo;
  final MarketAnalyticsService marketService;
  final SectorAnalyticsService sectorService;

  static const List<String> _majorIndexSymbols = [
    'NIFTY 50',
    'NIFTY 500',
    'NIFTY BANK',
    'NIFTY IT',
    'NIFTY PHARMA',
    'NIFTY AUTO',
    'NIFTY FMCG',
    'NIFTY METAL',
    'NIFTY REALTY',
    'NIFTY ENERGY',
    'NIFTY FIN SERVICE',
    'NIFTY PSU BANK',
  ];

  Future<MarketOverviewData> loadMarketOverview() async {
    final maxDateExpr = _db.dailyPrices.tradeDate.max();
    final priceCountExpr = _db.dailyPrices.id.count();
    final instCountExpr = _db.instruments.id.count();

    final priceStats = await (_db.selectOnly(
      _db.dailyPrices,
    )..addColumns([maxDateExpr, priceCountExpr])).getSingle();
    final instStats = await (_db.selectOnly(
      _db.instruments,
    )..addColumns([instCountExpr])).getSingle();

    final latestDate = priceStats.read(maxDateExpr);
    final totalPrices = priceStats.read(priceCountExpr) ?? 0;
    final totalInst = instStats.read(instCountExpr) ?? 0;

    final lastSyncRow =
        await (_db.select(_db.syncLogs)
              ..where((t) => t.status.isIn(['SUCCESS', 'PARTIAL_SUCCESS']))
              ..orderBy([(t) => OrderingTerm.desc(t.finishedAt)])
              ..limit(1))
            .getSingleOrNull();

    if (latestDate == null || totalPrices == 0) {
      return MarketOverviewData(
        latestTradeDate: null,
        lastSuccessfulSyncAt: lastSyncRow?.finishedAt,
        isStale: true,
        indices: const [],
        breadth: null,
        regime: null,
        participation: null,
        totalStoredInstruments: totalInst,
        totalStoredPrices: 0,
        hasAnyData: false,
      );
    }

    final isStale = _isOlderThanDays(latestDate, 4);

    // Load major index instruments.
    final indexRows = await (_db.select(
      _db.instruments,
    )..where((t) => t.symbol.isIn(_majorIndexSymbols))).get();
    final indexIds = indexRows.map((r) => r.id).toList();
    final indexPrices = indexIds.isNotEmpty
        ? await _analyticsRepo.loadPriceSeriesBatch(
            instrumentIds: indexIds,
            asOfDate: latestDate,
          )
        : <int, List<PriceObservation>>{};

    final indexItems = <IndexSummaryItem>[];
    final indexBySymbol = {for (final r in indexRows) r.symbol: r};
    for (final sym in _majorIndexSymbols) {
      final inst = indexBySymbol[sym];
      if (inst == null) continue;
      final obs = indexPrices[inst.id] ?? const [];
      if (obs.isEmpty) continue;
      final m = marketService.computeStockMetrics(
        instrumentId: inst.id,
        symbol: inst.symbol,
        asOfDate: latestDate,
        rawObservations: obs,
      );
      indexItems.add(
        IndexSummaryItem(
          instrumentId: inst.id,
          symbol: inst.symbol,
          name: inst.name,
          asOfDate: obs.last.tradeDate,
          latestClose: obs.last.close,
          return1dPct: m.returns[AnalyticsPeriod.d1]?.value,
          return1wPct: m.returns[AnalyticsPeriod.w1]?.value,
          return1mPct: m.returns[AnalyticsPeriod.m1]?.value,
          return3mPct: m.returns[AnalyticsPeriod.m3]?.value,
        ),
      );
    }

    // Load equities for breadth computation.
    final equityRows = await (_db.select(
      _db.instruments,
    )..where((t) => t.instrumentType.equals('EQUITY'))).get();
    final equityIds = equityRows.map((e) => e.id).toList();
    final equityPrices = equityIds.isNotEmpty
        ? await _analyticsRepo.loadPriceSeriesBatch(
            instrumentIds: equityIds,
            asOfDate: latestDate,
          )
        : <int, List<PriceObservation>>{};

    final breadth = equityIds.isNotEmpty
        ? marketService.computeBreadth(
            universe: 'NSE_EQUITIES',
            asOfDate: latestDate,
            constituentIds: equityIds,
            priceMap: equityPrices,
          )
        : null;

    // Sectors participation summary.
    final sectorSummaries = await loadSectorSummaries(asOfDate: latestDate);
    var outperforming = 0;
    var underperforming = 0;
    SectorSummaryItem? strongest;
    SectorSummaryItem? weakest;
    var withReturn = 0;

    for (final s in sectorSummaries) {
      final rs =
          s.performance.relativeStrengthVsNifty50[AnalyticsPeriod.m1]?.value ??
          s.performance.returns[AnalyticsPeriod.m1]?.value;
      if (rs != null) {
        withReturn++;
        if (rs >= 0) {
          outperforming++;
        } else {
          underperforming++;
        }
        if (strongest == null ||
            rs >
                (strongest
                        .performance
                        .relativeStrengthVsNifty50[AnalyticsPeriod.m1]
                        ?.value ??
                    strongest.performance.returns[AnalyticsPeriod.m1]?.value ??
                    -double.infinity)) {
          strongest = s;
        }
        if (weakest == null ||
            rs <
                (weakest
                        .performance
                        .relativeStrengthVsNifty50[AnalyticsPeriod.m1]
                        ?.value ??
                    weakest.performance.returns[AnalyticsPeriod.m1]?.value ??
                    double.infinity)) {
          weakest = s;
        }
      }
    }

    final sectorPositivePct = withReturn > 0
        ? (outperforming / withReturn) * 100.0
        : null;

    final nifty50Inst = indexBySymbol['NIFTY 50'];
    final nifty500Inst = indexBySymbol['NIFTY 500'];

    final regime = breadth != null
        ? marketService.computeMarketRegime(
            asOfDate: latestDate,
            breadth: breadth,
            nifty50Series: nifty50Inst != null
                ? indexPrices[nifty50Inst.id]
                : null,
            nifty500Series: nifty500Inst != null
                ? indexPrices[nifty500Inst.id]
                : null,
            sectorPositivePct: sectorPositivePct,
          )
        : null;

    final participation = withReturn > 0
        ? MarketParticipationSummary(
            totalSectorsWithData: withReturn,
            outperformingSectors: outperforming,
            underperformingSectors: underperforming,
            strongestSectorName: strongest?.performance.sectorName,
            strongestSectorReturnPct:
                strongest?.performance.returns[AnalyticsPeriod.m1]?.value,
            weakestSectorName: weakest?.performance.sectorName,
            weakestSectorReturnPct:
                weakest?.performance.returns[AnalyticsPeriod.m1]?.value,
          )
        : null;

    return MarketOverviewData(
      latestTradeDate: latestDate,
      lastSuccessfulSyncAt: lastSyncRow?.finishedAt,
      isStale: isStale,
      indices: indexItems,
      breadth: breadth,
      regime: regime,
      participation: participation,
      totalStoredInstruments: totalInst,
      totalStoredPrices: totalPrices,
      hasAnyData: true,
    );
  }

  Future<List<SectorSummaryItem>> loadSectorSummaries({
    String? asOfDate,
  }) async {
    final effectiveDate =
        asOfDate ??
        await (_db.selectOnly(_db.dailyPrices)
              ..addColumns([_db.dailyPrices.tradeDate.max()]))
            .map((r) => r.read(_db.dailyPrices.tradeDate.max()))
            .getSingleOrNull();

    if (effectiveDate == null) return const [];

    final sectorRows = await _db.select(_db.sectors).get();
    if (sectorRows.isEmpty) return const [];

    // Map classifications to sectors.
    final classRows = await (_db.select(
      _db.instrumentClassifications,
    )..where((t) => t.effectiveTo.isNull())).get();
    final membersBySector = <int, List<int>>{};
    for (final c in classRows) {
      membersBySector.putIfAbsent(c.sectorId, () => []).add(c.instrumentId);
    }

    // Load Nifty 50 benchmark if available.
    final nifty50Row = await (_db.select(
      _db.instruments,
    )..where((t) => t.symbol.equals('NIFTY 50'))).getSingleOrNull();

    final allIds = <int>{
      for (final list in membersBySector.values) ...list,
      ?nifty50Row?.id,
    }.toList();

    final priceMap = allIds.isNotEmpty
        ? await _analyticsRepo.loadPriceSeriesBatch(
            instrumentIds: allIds,
            asOfDate: effectiveDate,
          )
        : <int, List<PriceObservation>>{};

    final nifty50Series = nifty50Row != null ? priceMap[nifty50Row.id] : null;
    final nifty50Returns = (nifty50Series != null && nifty50Series.isNotEmpty)
        ? marketService
              .computeStockMetrics(
                instrumentId: nifty50Row!.id,
                symbol: 'NIFTY 50',
                asOfDate: effectiveDate,
                rawObservations: nifty50Series,
              )
              .returns
        : null;

    final items = <SectorSummaryItem>[];
    for (final sector in sectorRows) {
      final memberIds = membersBySector[sector.id] ?? const [];
      final perf = sectorService.computeSectorPerformance(
        sectorId: sector.id,
        sectorCode: sector.code,
        sectorName: sector.name,
        asOfDate: effectiveDate,
        constituentIds: memberIds,
        constituentPriceMap: priceMap,
        nifty50Returns: nifty50Returns,
      );
      final rotation = sectorService.computeSectorRotation(
        sectorId: sector.id,
        sectorCode: sector.code,
        sectorName: sector.name,
        asOfDate: effectiveDate,
        sectorSeries: null,
        nifty50Series: nifty50Series,
        coverage: perf.coverage,
      );
      items.add(
        SectorSummaryItem(
          performance: perf,
          rotation: rotation,
          constituentCount: memberIds.length,
        ),
      );
    }

    return items;
  }

  Future<SectorDetailData?> loadSectorDetail(int sectorId) async {
    final sector = await (_db.select(
      _db.sectors,
    )..where((t) => t.id.equals(sectorId))).getSingleOrNull();
    if (sector == null) return null;

    final effectiveDate =
        await (_db.selectOnly(_db.dailyPrices)
              ..addColumns([_db.dailyPrices.tradeDate.max()]))
            .map((r) => r.read(_db.dailyPrices.tradeDate.max()))
            .getSingleOrNull();

    if (effectiveDate == null) return null;

    final classRows =
        await (_db.select(_db.instrumentClassifications)..where(
              (t) => t.sectorId.equals(sectorId) & t.effectiveTo.isNull(),
            ))
            .get();
    final memberIds = classRows.map((c) => c.instrumentId).toList();

    final members = memberIds.isNotEmpty
        ? await (_db.select(
            _db.instruments,
          )..where((t) => t.id.isIn(memberIds))).get()
        : <Instrument>[];

    final nifty50Row = await (_db.select(
      _db.instruments,
    )..where((t) => t.symbol.equals('NIFTY 50'))).getSingleOrNull();

    final allIds = <int>{...memberIds, ?nifty50Row?.id}.toList();
    final priceMap = allIds.isNotEmpty
        ? await _analyticsRepo.loadPriceSeriesBatch(
            instrumentIds: allIds,
            asOfDate: effectiveDate,
          )
        : <int, List<PriceObservation>>{};

    final caMap = memberIds.isNotEmpty
        ? await _analyticsRepo.loadCorporateActionDatesBatch(
            instrumentIds: memberIds,
            asOfDate: effectiveDate,
          )
        : <int, List<String>>{};

    final nifty50Series = nifty50Row != null
        ? (priceMap[nifty50Row.id] ?? const [])
        : const <PriceObservation>[];
    final nifty50Returns = nifty50Series.isNotEmpty
        ? marketService
              .computeStockMetrics(
                instrumentId: nifty50Row!.id,
                symbol: 'NIFTY 50',
                asOfDate: effectiveDate,
                rawObservations: nifty50Series,
              )
              .returns
        : null;

    final perf = sectorService.computeSectorPerformance(
      sectorId: sector.id,
      sectorCode: sector.code,
      sectorName: sector.name,
      asOfDate: effectiveDate,
      constituentIds: memberIds,
      constituentPriceMap: priceMap,
      nifty50Returns: nifty50Returns,
    );
    final rotation = sectorService.computeSectorRotation(
      sectorId: sector.id,
      sectorCode: sector.code,
      sectorName: sector.name,
      asOfDate: effectiveDate,
      sectorSeries: null,
      nifty50Series: nifty50Series.isNotEmpty ? nifty50Series : null,
      coverage: perf.coverage,
    );

    final constituentItems = <SectorConstituentItem>[];
    for (final inst in members) {
      final obs = priceMap[inst.id] ?? const [];
      final m = marketService.computeStockMetrics(
        instrumentId: inst.id,
        symbol: inst.symbol,
        asOfDate: effectiveDate,
        rawObservations: obs,
        corporateActionExDates: caMap[inst.id] ?? const [],
        nifty50Returns: nifty50Returns,
      );
      constituentItems.add(
        SectorConstituentItem(
          instrumentId: inst.id,
          symbol: inst.symbol,
          companyName: inst.name,
          latestClose: obs.isNotEmpty ? obs.last.close : null,
          return1dPct: m.returns[AnalyticsPeriod.d1]?.value,
          return1mPct: m.returns[AnalyticsPeriod.m1]?.value,
          return3mPct: m.returns[AnalyticsPeriod.m3]?.value,
          rs3mVsNifty: m.rsVsNifty50[AnalyticsPeriod.m3]?.value,
          volumeRatio20d: m.volumeRatio20d.value,
          deliveryPct: m.deliveryPct,
          hasCorporateActionFlag: m.hasCorporateActionInWindow,
        ),
      );
    }

    return SectorDetailData(
      summary: SectorSummaryItem(
        performance: perf,
        rotation: rotation,
        constituentCount: members.length,
      ),
      constituents: constituentItems,
      priceSeries: const [],
      benchmarkSeries: nifty50Series,
      sourceLabel: '${sector.source} · ${perf.methodology.label}',
    );
  }

  bool _isOlderThanDays(String isoDate, int maxDays) {
    final dt = DateTime.tryParse(isoDate);
    if (dt == null) return true;
    return DateTime.now().toUtc().difference(dt.toUtc()).inDays > maxDays;
  }
}
