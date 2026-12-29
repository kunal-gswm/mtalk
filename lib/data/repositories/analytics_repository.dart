import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../domain/analytics/models/analytics_result.dart';
import '../../domain/analytics/models/market_breadth.dart';
import '../../domain/analytics/models/sector_performance.dart';
import '../../domain/analytics/models/stock_metrics_model.dart';

/// Batched read / transactional write repository supporting the Phase 2
/// analytics engine on Drift schema v1 (no raw market prices overwritten).
class AnalyticsRepository {
  AnalyticsRepository(this._db);

  final AppDatabase _db;

  /// Loads EOD observations up to [asOfDate] for a batch of [instrumentIds]
  /// in a single SQLite query (avoids N+1 queries for Nifty 500).
  Future<Map<int, List<PriceObservation>>> loadPriceSeriesBatch({
    required List<int> instrumentIds,
    required String asOfDate,
  }) async {
    if (instrumentIds.isEmpty) return const {};

    final rows =
        await (_db.select(_db.dailyPrices)
              ..where(
                (t) =>
                    t.instrumentId.isIn(instrumentIds) &
                    t.tradeDate.isSmallerOrEqualValue(asOfDate),
              )
              ..orderBy([
                (t) => OrderingTerm.asc(t.instrumentId),
                (t) => OrderingTerm.asc(t.tradeDate),
              ]))
            .get();

    final map = <int, List<PriceObservation>>{};
    for (final row in rows) {
      map
          .putIfAbsent(row.instrumentId, () => [])
          .add(
            PriceObservation(
              tradeDate: row.tradeDate,
              open: row.open,
              high: row.high,
              low: row.low,
              close: row.close,
              volume: row.volume,
              deliverablePct: row.deliverablePct,
            ),
          );
    }
    return map;
  }

  /// Loads known corporate action ex-dates up to [asOfDate] grouped by instrument.
  Future<Map<int, List<String>>> loadCorporateActionDatesBatch({
    required List<int> instrumentIds,
    required String asOfDate,
  }) async {
    if (instrumentIds.isEmpty) return const {};
    final rows =
        await (_db.select(_db.corporateActions)..where(
              (t) =>
                  t.instrumentId.isIn(instrumentIds) &
                  t.exDate.isSmallerOrEqualValue(asOfDate),
            ))
            .get();

    final map = <int, List<String>>{};
    for (final row in rows) {
      map.putIfAbsent(row.instrumentId, () => []).add(row.exDate);
    }
    return map;
  }

  /// Persists computed stock metrics idempotently inside a single transaction.
  Future<void> saveStockMetricsBatch({
    required List<ComputedStockMetrics> metrics,
    required String source,
    required DateTime computedAt,
  }) async {
    if (metrics.isEmpty) return;

    await _db.runInTransaction(() async {
      await _db.batch((batch) {
        for (final m in metrics) {
          batch.insert(
            _db.stockMetrics,
            StockMetricsCompanion.insert(
              instrumentId: m.instrumentId,
              asOfDate: m.asOfDate,
              metricVersion: Value(m.metricVersion),
              return1dPct: Value(m.returns[AnalyticsPeriod.d1]?.value),
              return1wPct: Value(m.returns[AnalyticsPeriod.w1]?.value),
              return1mPct: Value(m.returns[AnalyticsPeriod.m1]?.value),
              return3mPct: Value(m.returns[AnalyticsPeriod.m3]?.value),
              return6mPct: Value(m.returns[AnalyticsPeriod.m6]?.value),
              return1yPct: Value(m.returns[AnalyticsPeriod.y1]?.value),
              relativeStrengthScore: Value(
                m.rsVsNifty50[AnalyticsPeriod.m3]?.value,
              ),
              dma20: Value(m.sma20.value),
              dma50: Value(m.sma50.value),
              dma200: Value(m.sma200.value),
              volumeRatio20d: Value(m.volumeRatio20d.value),
              deliveryPctAvg20d: Value(m.deliveryPctAvg20d.value),
              pctFrom52wHigh: Value(m.pctFrom52wHigh.value),
              source: source,
              computedAt: computedAt,
            ),
            onConflict: DoUpdate(
              (old) => StockMetricsCompanion.insert(
                instrumentId: m.instrumentId,
                asOfDate: m.asOfDate,
                metricVersion: Value(m.metricVersion),
                return1dPct: Value(m.returns[AnalyticsPeriod.d1]?.value),
                return1wPct: Value(m.returns[AnalyticsPeriod.w1]?.value),
                return1mPct: Value(m.returns[AnalyticsPeriod.m1]?.value),
                return3mPct: Value(m.returns[AnalyticsPeriod.m3]?.value),
                return6mPct: Value(m.returns[AnalyticsPeriod.m6]?.value),
                return1yPct: Value(m.returns[AnalyticsPeriod.y1]?.value),
                relativeStrengthScore: Value(
                  m.rsVsNifty50[AnalyticsPeriod.m3]?.value,
                ),
                dma20: Value(m.sma20.value),
                dma50: Value(m.sma50.value),
                dma200: Value(m.sma200.value),
                volumeRatio20d: Value(m.volumeRatio20d.value),
                deliveryPctAvg20d: Value(m.deliveryPctAvg20d.value),
                pctFrom52wHigh: Value(m.pctFrom52wHigh.value),
                source: source,
                computedAt: computedAt,
              ),
              target: [
                _db.stockMetrics.instrumentId,
                _db.stockMetrics.asOfDate,
                _db.stockMetrics.metricVersion,
              ],
            ),
          );
        }
      });
    });
  }

  /// Persists computed sector metrics idempotently inside a single transaction.
  Future<void> saveSectorMetricsBatch({
    required List<SectorPerformanceSnapshot> sectors,
    required String source,
    required DateTime computedAt,
  }) async {
    if (sectors.isEmpty) return;

    await _db.runInTransaction(() async {
      await _db.batch((batch) {
        for (final s in sectors) {
          final companion = SectorMetricsCompanion.insert(
            sectorId: s.sectorId,
            asOfDate: s.asOfDate,
            metricVersion: Value(s.metricVersion),
            return1dPct: Value(s.returns[AnalyticsPeriod.d1]?.value),
            return1wPct: Value(s.returns[AnalyticsPeriod.w1]?.value),
            return1mPct: Value(s.returns[AnalyticsPeriod.m1]?.value),
            return3mPct: Value(s.returns[AnalyticsPeriod.m3]?.value),
            relativeStrengthVsNifty: Value(
              s.relativeStrengthVsNifty50[AnalyticsPeriod.m3]?.value,
            ),
            advancers: Value(s.advancers),
            decliners: Value(s.decliners),
            pctAboveDma50: Value(s.pctAboveSma50),
            pctAboveDma200: Value(s.pctAboveSma200),
            source: '$source:${s.methodology.label}',
            computedAt: computedAt,
          );
          batch.insert(
            _db.sectorMetrics,
            companion,
            onConflict: DoUpdate(
              (_) => companion,
              target: [
                _db.sectorMetrics.sectorId,
                _db.sectorMetrics.asOfDate,
                _db.sectorMetrics.metricVersion,
              ],
            ),
          );
        }
      });
    });
  }

  /// Persists computed market breadth metrics idempotently.
  Future<void> saveMarketMetrics({
    required MarketBreadthSnapshot breadth,
    required String source,
    required DateTime computedAt,
    double? indiaVixClose,
  }) async {
    final companion = MarketMetricsCompanion.insert(
      marketScope: breadth.universe,
      asOfDate: breadth.asOfDate,
      metricVersion: Value(breadth.metricVersion),
      totalIssues: Value(breadth.coverage.totalConstituents),
      advancers: Value(breadth.advancers),
      decliners: Value(breadth.decliners),
      unchanged: Value(breadth.unchanged),
      advanceDeclineRatio: Value(breadth.advanceDeclineRatio),
      pctAboveDma50: Value(breadth.pctAboveSma50),
      pctAboveDma200: Value(breadth.pctAboveSma200),
      new52wHighs: Value(breadth.new52wHighs),
      new52wLows: Value(breadth.new52wLows),
      indiaVixClose: Value(indiaVixClose),
      source: source,
      computedAt: computedAt,
    );

    await _db
        .into(_db.marketMetrics)
        .insert(
          companion,
          onConflict: DoUpdate(
            (_) => companion,
            target: [
              _db.marketMetrics.marketScope,
              _db.marketMetrics.asOfDate,
              _db.marketMetrics.metricVersion,
            ],
          ),
        );
  }
}
