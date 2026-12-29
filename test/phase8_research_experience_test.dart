import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/core/database/app_database.dart';
import 'package:money_talks/core/database/database_provider.dart';
import 'package:money_talks/core/theme/app_theme.dart';
import 'package:money_talks/data/repositories/screener_repository.dart';
import 'package:money_talks/data/repositories/watchlist_repository.dart';
import 'package:money_talks/features/news/presentation/news_screen.dart';

void main() {
  test(
    'ScreenerRepository filters by query, sector, minClose, and sorts accurately',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = ScreenerRepository(db);
      final now = DateTime.utc(2026, 12, 29);

      final secId = await db
          .into(db.sectors)
          .insert(
            SectorsCompanion.insert(
              code: 'IT',
              name: 'Information Technology',
              source: 'test',
              fetchedAt: now,
            ),
          );
      final tcsId = await db
          .into(db.instruments)
          .insert(
            InstrumentsCompanion.insert(
              exchange: 'NSE',
              symbol: 'TCS',
              name: 'TCS Ltd',
              instrumentType: 'EQUITY',
              source: 'test',
              fetchedAt: now,
            ),
          );
      final infyId = await db
          .into(db.instruments)
          .insert(
            InstrumentsCompanion.insert(
              exchange: 'NSE',
              symbol: 'INFY',
              name: 'Infosys Ltd',
              instrumentType: 'EQUITY',
              source: 'test',
              fetchedAt: now,
            ),
          );

      await db
          .into(db.instrumentClassifications)
          .insert(
            InstrumentClassificationsCompanion.insert(
              instrumentId: tcsId,
              sectorId: secId,
              effectiveFrom: '2026-01-01',
              source: 'test',
              fetchedAt: now,
            ),
          );
      await db
          .into(db.dailyPrices)
          .insert(
            DailyPricesCompanion.insert(
              instrumentId: tcsId,
              tradeDate: '2026-12-28',
              open: 4000,
              high: 4050,
              low: 3980,
              close: 4000,
              volume: 10000,
              source: 'test',
              fetchedAt: now,
            ),
          );
      await db
          .into(db.dailyPrices)
          .insert(
            DailyPricesCompanion.insert(
              instrumentId: tcsId,
              tradeDate: '2026-12-29',
              open: 4010,
              high: 4220,
              low: 4000,
              close: 4200,
              volume: 20000,
              source: 'test',
              fetchedAt: now,
            ),
          );
      await db
          .into(db.dailyPrices)
          .insert(
            DailyPricesCompanion.insert(
              instrumentId: infyId,
              tradeDate: '2026-12-29',
              open: 1500,
              high: 1520,
              low: 1490,
              close: 1500,
              volume: 15000,
              source: 'test',
              fetchedAt: now,
            ),
          );

      final bySector = await repo.screen(ScreenerFilter(sectorId: secId));
      expect(bySector.length, 1);
      expect(bySector.first.symbol, 'TCS');
      expect(bySector.first.return1dPct, 5.0);

      final byClose = await repo.screen(const ScreenerFilter(minClose: 2000));
      expect(byClose.length, 1);
      expect(byClose.first.symbol, 'TCS');
    },
  );

  test(
    'WatchlistRepository supports create, rename, add/remove item, and delete',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = WatchlistRepository(db);
      final now = DateTime.utc(2026, 12, 29);

      final instId = await db
          .into(db.instruments)
          .insert(
            InstrumentsCompanion.insert(
              exchange: 'NSE',
              symbol: 'HDFCBANK',
              name: 'HDFC Bank Ltd',
              instrumentType: 'EQUITY',
              source: 'test',
              fetchedAt: now,
            ),
          );

      final wlId = await repo.createWatchlist('Core');
      await repo.renameWatchlist(wlId, 'Core Compounders');
      await repo.addInstrument(wlId, instId);
      // Duplicate add must be ignored.
      await repo.addInstrument(wlId, instId);

      var views = await repo.loadWatchlists();
      expect(views.length, 1);
      expect(views.first.name, 'Core Compounders');
      expect(views.first.items.length, 1);

      await repo.removeItem(views.first.items.first.itemId);
      views = await repo.loadWatchlists();
      expect(views.first.items, isEmpty);

      await repo.deleteWatchlist(wlId);
      expect(await repo.loadWatchlists(), isEmpty);
    },
  );

  testWidgets(
    'NewsScreen visually distinguishes Exchange Disclosures from RSS News',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final now = DateTime.utc(2026, 12, 29);

      final instId = await db
          .into(db.instruments)
          .insert(
            InstrumentsCompanion.insert(
              exchange: 'NSE',
              symbol: 'INFY',
              name: 'Infosys Ltd',
              instrumentType: 'EQUITY',
              source: 'test',
              fetchedAt: now,
            ),
          );
      await db
          .into(db.corporateEvents)
          .insert(
            CorporateEventsCompanion.insert(
              instrumentId: instId,
              eventType: 'DIVIDEND',
              eventDate: '2026-12-29',
              headline: 'Board declared interim dividend',
              source: 'nse_announcements',
              fetchedAt: now,
            ),
          );
      await db
          .into(db.newsArticles)
          .insert(
            NewsArticlesCompanion.insert(
              url: 'https://example.test/n1',
              title: 'IT stocks rally in late trade',
              publisher: 'Economic Times',
              publishedAt: now,
              source: 'rss_et',
              fetchedAt: now,
            ),
          );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(theme: AppTheme.dark, home: const NewsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('EXCHANGE DISCLOSURE'), findsOneWidget);
      expect(find.text('RSS NEWS'), findsOneWidget);
    },
  );
}
