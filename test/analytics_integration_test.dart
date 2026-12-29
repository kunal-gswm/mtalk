import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/core/database/app_database.dart';
import 'package:money_talks/data/repositories/analytics_repository.dart';
import 'package:money_talks/domain/analytics/models/analytics_result.dart';
import 'package:money_talks/domain/analytics/services/analytics_orchestrator.dart';

void main() {
  late AppDatabase db;
  late AnalyticsRepository repo;
  late AnalyticsOrchestrator orchestrator;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = AnalyticsRepository(db);
    orchestrator = AnalyticsOrchestrator(repository: repo);
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'Orchestrator persists idempotently without modifying raw daily_prices',
    () async {
      final now = DateTime.utc(2025, 1, 25);

      final stockId = await db
          .into(db.instruments)
          .insert(
            InstrumentsCompanion.insert(
              exchange: 'NSE',
              symbol: 'ALPHA',
              name: 'Alpha Test Ltd',
              instrumentType: 'EQUITY',
              source: 'test_fixture',
              fetchedAt: now,
            ),
          );
      final sectorId = await db
          .into(db.sectors)
          .insert(
            SectorsCompanion.insert(
              code: 'BANK',
              name: 'Banking',
              source: 'test_fixture',
              fetchedAt: now,
            ),
          );

      final base = DateTime.utc(2025, 1, 1);
      for (var i = 0; i < 6; i++) {
        final date = base
            .add(Duration(days: i))
            .toIso8601String()
            .split('T')
            .first;
        final close = 100.0 + (i * 2.0);
        await db
            .into(db.dailyPrices)
            .insert(
              DailyPricesCompanion.insert(
                instrumentId: stockId,
                tradeDate: date,
                open: close,
                high: close + 1,
                low: close - 1,
                close: close,
                volume: 1000,
                source: 'test_fixture',
                fetchedAt: now,
              ),
            );
      }

      const asOfDate = '2025-01-06';

      final run1 = await orchestrator.runForUniverse(
        universeName: 'NIFTY_500',
        asOfDate: asOfDate,
        instrumentSymbols: {stockId: 'ALPHA'},
        sectors: [
          SectorUniverseInput(
            sectorId: sectorId,
            sectorCode: 'BANK',
            sectorName: 'Banking',
            constituentIds: [stockId],
          ),
        ],
      );

      // 1W return: ((110 / 100) - 1) * 100 = 10.0%
      expect(run1.stockMetrics.first.returns[AnalyticsPeriod.w1]?.value, 10.0);
      // Sector fell back to equal-weighted constituent methodology honestly.
      expect(
        run1.sectorPerformance.first.methodology.label,
        'EQUAL_WEIGHTED_CONSTITUENTS',
      );

      // Run a second time -> strictly idempotent (still 1 row per table).
      final run2 = await orchestrator.runForUniverse(
        universeName: 'NIFTY_500',
        asOfDate: asOfDate,
        instrumentSymbols: {stockId: 'ALPHA'},
        sectors: [
          SectorUniverseInput(
            sectorId: sectorId,
            sectorCode: 'BANK',
            sectorName: 'Banking',
            constituentIds: [stockId],
          ),
        ],
      );

      expect(run2.stockMetrics.first.returns[AnalyticsPeriod.w1]?.value, 10.0);

      final smRows = await db.select(db.stockMetrics).get();
      final secRows = await db.select(db.sectorMetrics).get();
      final mktRows = await db.select(db.marketMetrics).get();
      final priceRows = await db.select(db.dailyPrices).get();

      expect(smRows.length, 1);
      expect(smRows.first.return1wPct, 10.0);
      expect(secRows.length, 1);
      expect(secRows.first.source, contains('EQUAL_WEIGHTED_CONSTITUENTS'));
      expect(mktRows.length, 1);
      // Raw daily prices untouched.
      expect(priceRows.length, 6);
    },
  );
}
