import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/core/database/app_database.dart';
import 'package:money_talks/data/adapters/models/financial_statement_model.dart';
import 'package:money_talks/data/repositories/investment_thesis_repository.dart';
import 'package:money_talks/data/repositories/portfolio_research_repository.dart';
import 'package:money_talks/data/repositories/screener_repository.dart';
import 'package:money_talks/domain/services/company_intelligence/financial_quality_service.dart';
import 'package:money_talks/domain/services/company_intelligence/historical_valuation_service.dart';
import 'package:money_talks/domain/services/company_intelligence/peer_comparison_service.dart';
import 'package:money_talks/domain/services/screener/screener_models.dart';

void main() {
  group('ScreenerRepository Integration Audit (D1)', () {
    late AppDatabase db;
    late ScreenerRepository repo;
    late int itSectorId;
    late int bankSectorId;
    late int tcsId;
    late int infyId;
    late int hdfcId;

    setUp(() async {
      final now = DateTime.now().toUtc();
      db = AppDatabase(NativeDatabase.memory());
      repo = ScreenerRepository(db);

      itSectorId = await db
          .into(db.sectors)
          .insert(
            SectorsCompanion.insert(
              code: 'IT',
              name: 'Information Technology',
              source: 'test_fixture',
              fetchedAt: now,
            ),
          );
      bankSectorId = await db
          .into(db.sectors)
          .insert(
            SectorsCompanion.insert(
              code: 'BANK',
              name: 'Banking',
              source: 'test_fixture',
              fetchedAt: now,
            ),
          );

      tcsId = await db
          .into(db.instruments)
          .insert(
            InstrumentsCompanion.insert(
              exchange: 'NSE',
              symbol: 'TCS',
              name: 'TCS Ltd',
              instrumentType: 'EQUITY',
              source: 'test_fixture',
              fetchedAt: now,
            ),
          );
      infyId = await db
          .into(db.instruments)
          .insert(
            InstrumentsCompanion.insert(
              exchange: 'NSE',
              symbol: 'INFY',
              name: 'Infosys Ltd',
              instrumentType: 'EQUITY',
              source: 'test_fixture',
              fetchedAt: now,
            ),
          );
      hdfcId = await db
          .into(db.instruments)
          .insert(
            InstrumentsCompanion.insert(
              exchange: 'NSE',
              symbol: 'HDFCBANK',
              name: 'HDFC Bank Ltd',
              instrumentType: 'EQUITY',
              source: 'test_fixture',
              fetchedAt: now,
            ),
          );

      for (final pair in [
        (tcsId, itSectorId),
        (infyId, itSectorId),
        (hdfcId, bankSectorId),
      ]) {
        await db
            .into(db.instrumentClassifications)
            .insert(
              InstrumentClassificationsCompanion.insert(
                instrumentId: pair.$1,
                sectorId: pair.$2,
                effectiveFrom: '2026-01-01',
                source: 'test_fixture',
                fetchedAt: now,
              ),
            );
      }

      // Persisted shareholding: TCS has 2 quarters (+1.5pp QoQ promoter change)
      final shQ1 = await db
          .into(db.shareholdingPeriods)
          .insert(
            ShareholdingPeriodsCompanion.insert(
              instrumentId: tcsId,
              reportingPeriod: '2025-12-31',
              source: 'test_fixture',
              sourceRecordId: 'TCS-Q1',
              retrievalTimestamp: now,
            ),
          );
      await db
          .into(db.shareholdingLineItems)
          .insert(
            ShareholdingLineItemsCompanion.insert(
              shareholdingPeriodId: shQ1,
              originalCategory: 'Promoter',
              normalizedCategory: 'PROMOTER',
              percentageHeld: const Value(70.0),
            ),
          );
      final shQ2 = await db
          .into(db.shareholdingPeriods)
          .insert(
            ShareholdingPeriodsCompanion.insert(
              instrumentId: tcsId,
              reportingPeriod: '2026-03-31',
              source: 'test_fixture',
              sourceRecordId: 'TCS-Q2',
              retrievalTimestamp: now,
            ),
          );
      await db
          .into(db.shareholdingLineItems)
          .insert(
            ShareholdingLineItemsCompanion.insert(
              shareholdingPeriodId: shQ2,
              originalCategory: 'Promoter',
              normalizedCategory: 'PROMOTER',
              percentageHeld: const Value(71.5),
            ),
          );

      // Persisted financials for TCS (2 comparable annual consolidated periods)
      final fp2025 = await db
          .into(db.financialPeriods)
          .insert(
            FinancialPeriodsCompanion.insert(
              instrumentId: tcsId,
              periodEnd: '2025-03-31',
              periodType: 'ANNUAL',
              scope: 'CONSOLIDATED',
              currency: const Value('INR'),
              unit: const Value('CRORE'),
              source: 'test_fixture',
              fetchedAt: now,
            ),
          );
      await db
          .into(db.financialLineItems)
          .insert(
            FinancialLineItemsCompanion.insert(
              periodId: fp2025,
              lineCode: 'REVENUE',
              displayLabel: 'Revenue from operations',
              statementType: 'INCOME',
              value: 1000,
              source: 'test_fixture',
              fetchedAt: now,
            ),
          );
      await db
          .into(db.financialLineItems)
          .insert(
            FinancialLineItemsCompanion.insert(
              periodId: fp2025,
              lineCode: 'PAT',
              displayLabel: 'Profit after tax',
              statementType: 'INCOME',
              value: 200,
              source: 'test_fixture',
              fetchedAt: now,
            ),
          );

      final fp2026 = await db
          .into(db.financialPeriods)
          .insert(
            FinancialPeriodsCompanion.insert(
              instrumentId: tcsId,
              periodEnd: '2026-03-31',
              periodType: 'ANNUAL',
              scope: 'CONSOLIDATED',
              currency: const Value('INR'),
              unit: const Value('CRORE'),
              source: 'test_fixture',
              fetchedAt: now,
            ),
          );
      for (final item in [
        ('REVENUE', 'INCOME', 1200.0),
        ('PAT', 'INCOME', 240.0),
        ('PBT', 'INCOME', 300.0),
        ('FINANCE_COSTS', 'INCOME', 20.0),
        ('TOTAL_EQUITY', 'BALANCE_SHEET', 1000.0),
        ('BORROWINGS', 'BALANCE_SHEET', 100.0),
      ]) {
        await db
            .into(db.financialLineItems)
            .insert(
              FinancialLineItemsCompanion.insert(
                periodId: fp2026,
                lineCode: item.$1,
                displayLabel: item.$1,
                statementType: item.$2,
                value: item.$3,
                source: 'test_fixture',
                fetchedAt: now,
              ),
            );
      }
    });

    tearDown(() async => db.close());

    test('Invalid universeRef returns empty instead of all equities', () async {
      final secEmpty = await repo.screenAdvanced(
        const AdvancedScreenerQuery(
          universeType: ScreenerUniverseType.sector,
          universeRef: 'not_an_id',
        ),
      );
      expect(secEmpty.totalMatches, 0);

      final wlEmpty = await repo.screenAdvanced(
        const AdvancedScreenerQuery(
          universeType: ScreenerUniverseType.watchlist,
          universeRef: null,
        ),
      );
      expect(wlEmpty.totalMatches, 0);

      final idxEmpty = await repo.screenAdvanced(
        const AdvancedScreenerQuery(
          universeType: ScreenerUniverseType.marketIndex,
          universeRef: 'MISSING_INDEX',
        ),
      );
      expect(idxEmpty.totalMatches, 0);
    });

    test(
      'Valid sector filter + persisted growth & promoterChangeQoq work',
      () async {
        final res = await repo.screenAdvanced(
          AdvancedScreenerQuery(
            universeType: ScreenerUniverseType.sector,
            universeRef: '$itSectorId',
            conditions: const [
              ScreenerCondition(
                metric: ScreenerMetric.promoterChangeQoq,
                min: 1.0,
              ),
              ScreenerCondition(
                metric: ScreenerMetric.revenueGrowthYoy,
                min: 15.0,
              ),
              ScreenerCondition(metric: ScreenerMetric.debtToEquity, max: 0.5),
            ],
          ),
        );
        expect(res.totalMatches, 1);
        final tcs = res.items.single;
        expect(tcs.symbol, 'TCS');
        expect(tcs.valueOf(ScreenerMetric.promoterChangeQoq), 1.5);
        expect(tcs.valueOf(ScreenerMetric.revenueGrowthYoy), 20.0);
        expect(tcs.valueOf(ScreenerMetric.profitGrowthYoy), 20.0);
        expect(tcs.valueOf(ScreenerMetric.netProfitMargin), 20.0);
        expect(tcs.valueOf(ScreenerMetric.debtToEquity), 0.1);
      },
    );
  });

  group('PeerComparisonService Audit (D9)', () {
    test('Rejects duplicate symbols', () {
      const svc = PeerComparisonService();
      final res = svc.compare(const [
        PeerCompanyInput(symbol: 'TCS', companyName: 'TCS'),
        PeerCompanyInput(symbol: 'tcs', companyName: 'TCS Duplicate'),
      ]);
      expect(res.isValid, isFalse);
      expect(res.validationError, contains('Duplicate'));
    });
  });

  group('HistoricalValuationService Boundary Audit (D6)', () {
    test('Same effectiveAvailableDate tie-breaks by latest periodEnd', () {
      const svc = HistoricalValuationService();
      final res = svc.compute(
        prices: const [
          HistoricalPricePoint(tradeDate: '2026-02-01', close: 200),
          HistoricalPricePoint(tradeDate: '2026-01-31', close: 200),
        ],
        financials: const [
          PointInTimeFinancialPoint(
            periodEnd: '2025-12-31',
            effectiveAvailableDate: '2026-02-01',
            scope: FinancialScope.consolidated,
            eps: 20,
          ),
          PointInTimeFinancialPoint(
            periodEnd: '2025-09-30',
            effectiveAvailableDate: '2026-02-01',
            scope: FinancialScope.consolidated,
            eps: 10,
          ),
        ],
      );
      expect(res.series[0].tradeDate, '2026-01-31');
      expect(res.series[0].pe, isNull); // Before availability date
      expect(res.series[1].tradeDate, '2026-02-01');
      expect(res.series[1].sourcePeriodEnd, '2025-12-31');
      expect(res.series[1].pe, 10.0);
    });
  });

  group('FinancialQualityService Audit (D7)', () {
    test('Missing patGrowth prevents STRONG classification', () {
      const svc = FinancialQualityService();
      final report = svc.evaluate(revenueGrowthPct: 25.0, patGrowthPct: null);
      final growth = report.pillars.firstWhere((p) => p.pillarName == 'Growth');
      expect(growth.status, QualityPillarStatus.adequate);
      expect(growth.missingMetrics, contains('PAT growth'));
    });
  });

  group('InvestmentThesisRepository Audit (D4)', () {
    late AppDatabase db;
    late InvestmentThesisRepository repo;
    late int instId;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      repo = InvestmentThesisRepository(db);
      instId = await db
          .into(db.instruments)
          .insert(
            InstrumentsCompanion.insert(
              exchange: 'NSE',
              symbol: 'TCS',
              name: 'TCS Ltd',
              instrumentType: 'EQUITY',
              source: 'test_fixture',
              fetchedAt: DateTime.now().toUtc(),
            ),
          );
    });

    tearDown(() async => db.close());

    test(
      'Edit thesis, skip redundant status change, delete transactionally',
      () async {
        final id = await repo.createThesis(
          instrumentId: instId,
          title: 'Initial',
          summary: 'Initial summary',
        );
        await repo.editThesis(
          thesisId: id,
          title: 'Updated Title',
          summary: 'Updated summary',
          keyDrivers: 'Cloud deals',
          editNote: 'Refined after results',
        );
        await repo.updateStatus(
          thesisId: id,
          newStatus: ThesisStatus.researching,
          reason: '', // redundant no-op
        );
        var all = await repo.listTheses(query: 'Updated');
        expect(all.single.title, 'Updated Title');
        expect(all.single.updates.length, 2); // creation + edit note only

        await repo.deleteThesis(id);
        all = await repo.listTheses();
        expect(all, isEmpty);
        final remainingUpdates = await db.select(db.thesisUpdates).get();
        expect(remainingUpdates, isEmpty);
      },
    );
  });

  group('Portfolio Accounting Audit (D2)', () {
    late AppDatabase db;
    late PortfolioResearchRepository repo;
    late int pfId;
    late int tcsId;

    setUp(() async {
      final now = DateTime.now().toUtc();
      db = AppDatabase(NativeDatabase.memory());
      repo = PortfolioResearchRepository(db);
      pfId = await repo.createPortfolio(name: 'Audit Portfolio');
      tcsId = await db
          .into(db.instruments)
          .insert(
            InstrumentsCompanion.insert(
              exchange: 'NSE',
              symbol: 'TCS',
              name: 'TCS Ltd',
              instrumentType: 'EQUITY',
              source: 'test_fixture',
              fetchedAt: now,
            ),
          );
    });

    tearDown(() async => db.close());

    test(
      'Rejects oversell, negative fees, and invalid tradeDate atomically',
      () async {
        await repo.recordTransaction(
          portfolioId: pfId,
          instrumentId: tcsId,
          transactionType: 'BUY',
          tradeDate: '2026-01-01',
          quantity: 10,
          price: 100,
          fees: 10,
        );

        await expectLater(
          () => repo.recordTransaction(
            portfolioId: pfId,
            instrumentId: tcsId,
            transactionType: 'SELL',
            tradeDate: '2026-01-02',
            quantity: 15, // exceeds held 10
            price: 120,
          ),
          throwsStateError,
        );

        await expectLater(
          () => repo.recordTransaction(
            portfolioId: pfId,
            instrumentId: tcsId,
            transactionType: 'BUY',
            tradeDate: '2026-01-02',
            quantity: 1,
            price: 100,
            fees: -5,
          ),
          throwsArgumentError,
        );

        await expectLater(
          () => repo.recordTransaction(
            portfolioId: pfId,
            instrumentId: tcsId,
            transactionType: 'BUY',
            tradeDate: '02-01-2026', // wrong format
            quantity: 1,
            price: 100,
          ),
          throwsArgumentError,
        );

        // Original position intact after rejected transactions
        final pf = (await repo.loadPortfolios()).single;
        expect(pf.positions.single.quantity, 10);
        expect(pf.totalInvestedValue, 1010); // 10*100 + 10 fee
        expect(pf.totalMarketValue, isNull); // missing EOD price != 0
        expect(pf.missingPriceCount, 1);
      },
    );

    test(
      'Full closure followed by new BUY resets average cost cleanly',
      () async {
        await repo.recordTransaction(
          portfolioId: pfId,
          instrumentId: tcsId,
          transactionType: 'BUY',
          tradeDate: '2026-01-01',
          quantity: 10,
          price: 100,
        );
        await repo.recordTransaction(
          portfolioId: pfId,
          instrumentId: tcsId,
          transactionType: 'SELL',
          tradeDate: '2026-01-02',
          quantity: 10,
          price: 150,
        );
        var pf = (await repo.loadPortfolios()).single;
        expect(pf.positions, isEmpty);

        await repo.recordTransaction(
          portfolioId: pfId,
          instrumentId: tcsId,
          transactionType: 'BUY',
          tradeDate: '2026-01-03',
          quantity: 5,
          price: 200,
        );
        pf = (await repo.loadPortfolios()).single;
        expect(pf.positions.single.quantity, 5);
        expect(pf.positions.single.avgPurchasePrice, 200);
        expect(pf.totalInvestedValue, 1000);
      },
    );
  });

  group('Real v2 -> v3 SQLite Migration Audit (D8)', () {
    test(
      'Upgrading a v2 file-backed DB preserves v2 rows and adds 6 v3 tables',
      () async {
        final tempDir = Directory.systemTemp.createTempSync('mt_v2_v3_');
        final dbFile = File('${tempDir.path}/mig_v2_v3.sqlite');
        addTearDown(() {
          if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
        });

        // Step 1: Create genuine v3 DB, drop v3 tables, set user_version = 2,
        // and insert representative v2 data.
        var db = AppDatabase(NativeDatabase(dbFile));
        await db.customStatement('SELECT 1');
        final now = DateTime.now().toUtc();
        await db
            .into(db.instruments)
            .insert(
              InstrumentsCompanion.insert(
                exchange: 'NSE',
                symbol: 'V2SURVIVE',
                name: 'Survived Migration Ltd',
                instrumentType: 'EQUITY',
                source: 'test_fixture',
                fetchedAt: now,
              ),
            );
        for (final tbl in [
          'portfolio_transactions',
          'portfolio_positions',
          'research_portfolios',
          'thesis_updates',
          'investment_theses',
          'saved_screening_strategies',
        ]) {
          await db.customStatement('DROP TABLE IF EXISTS $tbl');
        }
        await db.customStatement('DROP TABLE IF EXISTS financial_line_items');
        await db.customStatement('DROP TABLE IF EXISTS financial_periods');
        await db.customStatement('''
          CREATE TABLE financial_periods (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            instrument_id INTEGER NOT NULL REFERENCES instruments(id),
            period_start TEXT,
            period_end TEXT NOT NULL,
            period_type TEXT NOT NULL,
            scope TEXT NOT NULL,
            currency TEXT NOT NULL DEFAULT 'INR',
            unit TEXT NOT NULL DEFAULT 'CRORE',
            is_audited INTEGER NOT NULL DEFAULT 0,
            source TEXT NOT NULL,
            fetched_at INTEGER NOT NULL,
            UNIQUE(instrument_id, period_end, period_type, scope, source)
          )
        ''');
        await db.customStatement('''
          CREATE TABLE financial_line_items (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            period_id INTEGER NOT NULL REFERENCES financial_periods(id),
            statement_type TEXT NOT NULL,
            line_code TEXT NOT NULL,
            display_label TEXT NOT NULL,
            value REAL NOT NULL,
            currency TEXT NOT NULL DEFAULT 'INR',
            unit TEXT NOT NULL DEFAULT 'CRORE',
            source TEXT NOT NULL,
            fetched_at INTEGER NOT NULL,
            UNIQUE(period_id, statement_type, line_code)
          )
        ''');
        await db.customStatement('PRAGMA user_version = 2');
        await db.close();

        // Step 2: Reopen with AppDatabase (schemaVersion = 3) -> triggers onUpgrade(2 -> 3)
        db = AppDatabase(NativeDatabase(dbFile));
        final insts = await db.select(db.instruments).get();
        expect(insts.single.symbol, 'V2SURVIVE');

        final tables = await db
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
            )
            .get();
        final tableNames = tables.map((r) => r.read<String>('name')).toSet();
        expect(tableNames.length, 30);
        expect(tableNames, contains('saved_screening_strategies'));
        expect(tableNames, contains('investment_theses'));
        expect(tableNames, contains('thesis_updates'));
        expect(tableNames, contains('research_portfolios'));
        expect(tableNames, contains('portfolio_positions'));
        expect(tableNames, contains('portfolio_transactions'));

        final ver =
            await (db.select(db.appMetadata)
                  ..where((t) => t.key.equals('schema_initialized_version')))
                .getSingle();
        expect(int.parse(ver.value), greaterThanOrEqualTo(3));

        await db.close();
      },
    );
  });
}
