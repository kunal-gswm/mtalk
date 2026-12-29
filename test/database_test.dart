import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/core/database/app_database.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'Creates all 20 required tables and records schema version metadata',
    () async {
      final rows = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' ORDER BY name",
          )
          .get();

      final tableNames = rows.map((r) => r.read<String>('name')).toSet();

      const expectedTables = {
        'instruments',
        'sectors',
        'industries',
        'instrument_classifications',
        'index_constituents',
        'daily_prices',
        'corporate_actions',
        'stock_metrics',
        'sector_metrics',
        'market_metrics',
        'financial_periods',
        'financial_line_items',
        'news_articles',
        'news_entities',
        'corporate_events',
        'watchlists',
        'watchlist_items',
        'research_notes',
        'sync_logs',
        'app_metadata',
        'shareholding_periods',
        'shareholding_line_items',
        'corporate_action_adjustments',
        'share_capital_history',
        'saved_screening_strategies',
        'investment_theses',
        'thesis_updates',
        'research_portfolios',
        'portfolio_positions',
        'portfolio_transactions',
      };

      expect(tableNames, containsAll(expectedTables));
      expect(tableNames.length, expectedTables.length);

      final meta = await (db.select(
        db.appMetadata,
      )..where((t) => t.key.equals('schema_initialized_version'))).getSingle();
      expect(meta.value, '5');
    },
  );

  test('No fabricated market data is seeded on creation', () async {
    final instrumentCount = await db.select(db.instruments).get();
    final priceCount = await db.select(db.dailyPrices).get();
    final newsCount = await db.select(db.newsArticles).get();

    expect(instrumentCount, isEmpty);
    expect(priceCount, isEmpty);
    expect(newsCount, isEmpty);
  });

  test('Enforces foreign key constraints on daily_prices', () async {
    final now = DateTime.now().toUtc();

    await expectLater(
      () => db
          .into(db.dailyPrices)
          .insert(
            DailyPricesCompanion.insert(
              instrumentId: 99999,
              tradeDate: '2026-01-01',
              open: 100,
              high: 105,
              low: 99,
              close: 103,
              volume: 1000,
              source: 'test_fixture',
              fetchedAt: now,
            ),
          ),
      throwsA(isA<SqliteException>()),
    );
  });

  test(
    'Enforces unique constraint on (instrument_id, trade_date, source)',
    () async {
      final now = DateTime.now().toUtc();

      final id = await db
          .into(db.instruments)
          .insert(
            InstrumentsCompanion.insert(
              exchange: 'NSE',
              symbol: 'TESTSYM',
              name: 'Test Instrument Only',
              instrumentType: 'EQUITY',
              source: 'test_fixture',
              fetchedAt: now,
            ),
          );

      final entry = DailyPricesCompanion.insert(
        instrumentId: id,
        tradeDate: '2026-01-02',
        open: 10,
        high: 12,
        low: 9,
        close: 11,
        volume: 500,
        source: 'test_fixture',
        fetchedAt: now,
      );

      await db.into(db.dailyPrices).insert(entry);
      await expectLater(
        () => db.into(db.dailyPrices).insert(entry),
        throwsA(isA<SqliteException>()),
      );
    },
  );

  test('Rolls back transaction on failure', () async {
    final now = DateTime.now().toUtc();

    await expectLater(
      () => db.runInTransaction(() async {
        await db
            .into(db.watchlists)
            .insert(
              WatchlistsCompanion.insert(
                name: 'Rollback Test',
                createdAt: Value(now),
                updatedAt: Value(now),
              ),
            );
        throw StateError('Simulated failure');
      }),
      throwsStateError,
    );

    final watchlists = await db.select(db.watchlists).get();
    expect(watchlists, isEmpty);
  });
}
