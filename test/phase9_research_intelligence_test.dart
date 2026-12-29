import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/core/database/app_database.dart';
import 'package:money_talks/data/adapters/models/financial_statement_model.dart';
import 'package:money_talks/data/repositories/investment_thesis_repository.dart';
import 'package:money_talks/data/repositories/portfolio_research_repository.dart';
import 'package:money_talks/data/repositories/screener_repository.dart';
import 'package:money_talks/data/repositories/screening_strategy_repository.dart';
import 'package:money_talks/domain/services/company_intelligence/company_intelligence_models.dart';
import 'package:money_talks/domain/services/company_intelligence/financial_quality_service.dart';
import 'package:money_talks/domain/services/company_intelligence/historical_valuation_service.dart';
import 'package:money_talks/domain/services/company_intelligence/peer_comparison_service.dart';
import 'package:money_talks/domain/services/screener/screener_engine.dart';
import 'package:money_talks/domain/services/screener/screener_models.dart';

void main() {
  group('ScreenerEngine (Workstream A)', () {
    const engine = ScreenerEngine();
    final candidates = [
      const ScreenerCandidateSnapshot(
        instrumentId: 1,
        symbol: 'AAA',
        companyName: 'Alpha Ltd',
        metrics: {
          ScreenerMetric.roce: 22.0,
          ScreenerMetric.debtToEquity: 0.2,
          ScreenerMetric.promoterHolding: 65.0,
        },
      ),
      const ScreenerCandidateSnapshot(
        instrumentId: 2,
        symbol: 'BBB',
        companyName: 'Beta Ltd',
        metrics: {
          ScreenerMetric.roce: 18.0,
          ScreenerMetric.debtToEquity: 0.8,
          ScreenerMetric.promoterHolding: null, // missing disclosure != 0
        },
      ),
      const ScreenerCandidateSnapshot(
        instrumentId: 3,
        symbol: 'CCC',
        companyName: 'Gamma Ltd',
        metrics: {
          ScreenerMetric.roce: 8.0,
          ScreenerMetric.debtToEquity: 1.5,
          ScreenerMetric.promoterHolding: 45.0,
        },
      ),
    ];

    test('AND conditions exclude missing values by default', () {
      final res = engine.evaluate(
        candidates,
        const AdvancedScreenerQuery(
          conditions: [
            ScreenerCondition(metric: ScreenerMetric.roce, min: 15),
            ScreenerCondition(metric: ScreenerMetric.promoterHolding, max: 70),
          ],
          sortMetric: ScreenerMetric.roce,
          sortDescending: true,
        ),
      );
      expect(res.validationError, isNull);
      expect(res.totalMatches, 1);
      expect(res.items.single.symbol, 'AAA');
    });

    test('OR conditions and includeMissing work as specified', () {
      final res = engine.evaluate(
        candidates,
        const AdvancedScreenerQuery(
          logicOperator: ScreenerLogicOperator.or,
          conditions: [
            ScreenerCondition(metric: ScreenerMetric.roce, min: 20),
            ScreenerCondition(
              metric: ScreenerMetric.promoterHolding,
              max: 40,
              includeMissing: true,
            ),
          ],
          sortMetric: ScreenerMetric.roce,
        ),
      );
      expect(res.items.map((e) => e.symbol).toList(), ['AAA', 'BBB']);
    });

    test('Rejects invalid min > max condition', () {
      final res = engine.evaluate(
        candidates,
        const AdvancedScreenerQuery(
          conditions: [
            ScreenerCondition(metric: ScreenerMetric.pe, min: 30, max: 10),
          ],
        ),
      );
      expect(res.validationError, isNotNull);
      expect(res.items, isEmpty);
    });

    test('Pagination slices results deterministically', () {
      final p0 = engine.evaluate(
        candidates,
        const AdvancedScreenerQuery(
          sortMetric: ScreenerMetric.roce,
          page: 0,
          pageSize: 2,
        ),
      );
      final p1 = engine.evaluate(
        candidates,
        const AdvancedScreenerQuery(
          sortMetric: ScreenerMetric.roce,
          page: 1,
          pageSize: 2,
        ),
      );
      expect(p0.items.length, 2);
      expect(p0.hasMore, isTrue);
      expect(p1.items.single.symbol, 'CCC');
      expect(p1.hasMore, isFalse);
    });
  });

  group('PeerComparisonService (Workstream C)', () {
    const service = PeerComparisonService();

    test('Enforces 2-6 company bounds', () {
      final res = service.compare([
        const PeerCompanyInput(symbol: 'ONE', companyName: 'Only One'),
      ]);
      expect(res.isValid, isFalse);
    });

    test('Emits compatibility warning on mixed scopes and picks leaders', () {
      final res = service.compare([
        const PeerCompanyInput(
          symbol: 'TCS',
          companyName: 'TCS',
          scope: FinancialScope.consolidated,
          periodType: 'ANNUAL',
          unit: 'CRORE',
          currency: 'INR',
          metrics: {'roePct': 45.0, 'debtToEquity': 0.05},
        ),
        const PeerCompanyInput(
          symbol: 'INFY',
          companyName: 'Infosys',
          scope: FinancialScope.standalone,
          periodType: 'ANNUAL',
          unit: 'CRORE',
          currency: 'INR',
          metrics: {'roePct': 32.0, 'debtToEquity': 0.02},
        ),
      ]);
      expect(res.isValid, isTrue);
      expect(res.compatibilityWarnings, hasLength(1));
      final roe = res.comparisons.firstWhere((c) => c.metricKey == 'roePct');
      final de = res.comparisons.firstWhere(
        (c) => c.metricKey == 'debtToEquity',
      );
      expect(roe.leaderSymbol, 'TCS');
      expect(de.leaderSymbol, 'INFY');
    });
  });

  group('HistoricalValuationService (Workstream D)', () {
    const service = HistoricalValuationService();

    test(
      'No look-ahead bias: ignores filings until effectiveAvailableDate',
      () {
        final res = service.compute(
          prices: const [
            HistoricalPricePoint(tradeDate: '2026-01-10', close: 100),
            HistoricalPricePoint(tradeDate: '2026-02-15', close: 120),
            HistoricalPricePoint(tradeDate: '2026-03-15', close: 150),
          ],
          financials: const [
            PointInTimeFinancialPoint(
              periodEnd: '2025-12-31',
              effectiveAvailableDate: '2026-02-01',
              scope: FinancialScope.consolidated,
              eps: 10,
            ),
          ],
        );
        expect(res.series[0].pe, isNull); // Jan 10 < Feb 1 filing date
        expect(res.series[1].pe, 12.0);
        expect(res.series[2].pe, 15.0);
        expect(res.peStats.observationCount, 2);
        expect(res.peStats.currentPercentile, 100.0);
      },
    );
  });

  group('FinancialQualityService (Workstream E)', () {
    const service = FinancialQualityService();

    test('Produces traceable pillars and honest coverage', () {
      final report = service.evaluate(
        profitability: const ProfitabilitySnapshot(
          operatingMarginPct: 22,
          netProfitMarginPct: 16,
          roePct: 24,
          rocePct: 26,
        ),
        balanceSheet: const BalanceSheetSnapshot(
          debtToEquity: 0.1,
          netDebt: -100,
        ),
        cashFlow: const CashFlowSnapshot(
          operatingCashFlow: 500,
          ocfToPatRatio: 1.05,
        ),
        revenueGrowthPct: 14,
        patGrowthPct: 18,
      );
      expect(report.dataCoveragePct, 100);
      expect(
        report.pillars.every((p) => p.status == QualityPillarStatus.strong),
        isTrue,
      );
    });
  });

  group('Phase 9 Drift v3 Persistence (Workstreams B, F, G)', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('moneytalks_p9_');
      dbFile = File('${tempDir.path}/p9.sqlite');
    });

    tearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    test(
      'Strategies, theses, and manual portfolios persist across reopen',
      () async {
        final now = DateTime.now().toUtc();
        var db = AppDatabase(NativeDatabase(dbFile));

        // Seed minimal equity + prices + sector
        final sectorId = await db
            .into(db.sectors)
            .insert(
              SectorsCompanion.insert(
                code: 'IT',
                name: 'Information Technology',
                source: 'test_fixture',
                fetchedAt: now,
              ),
            );
        final instId = await db
            .into(db.instruments)
            .insert(
              InstrumentsCompanion.insert(
                exchange: 'NSE',
                symbol: 'TCS',
                name: 'TCS Test',
                instrumentType: 'EQUITY',
                source: 'test_fixture',
                fetchedAt: now,
              ),
            );
        await db
            .into(db.instrumentClassifications)
            .insert(
              InstrumentClassificationsCompanion.insert(
                instrumentId: instId,
                sectorId: sectorId,
                effectiveFrom: '2026-01-01',
                source: 'test_fixture',
                fetchedAt: now,
              ),
            );
        await db
            .into(db.dailyPrices)
            .insert(
              DailyPricesCompanion.insert(
                instrumentId: instId,
                tradeDate: '2026-01-05',
                open: 3900,
                high: 4050,
                low: 3890,
                close: 4000,
                volume: 100000,
                source: 'test_fixture',
                fetchedAt: now,
              ),
            );

        // Saved screening strategy CRUD + duplicate
        final stratRepo = ScreeningStrategyRepository(db);
        final sId = await stratRepo.saveStrategy(
          name: 'High ROCE Quality',
          description: 'Quality baseline',
          query: const AdvancedScreenerQuery(
            conditions: [
              ScreenerCondition(metric: ScreenerMetric.roce, min: 15),
            ],
          ),
        );
        final dupId = await stratRepo.duplicateStrategy(sId);
        expect(dupId, isNotNull);

        // Investment thesis lifecycle
        final thesisRepo = InvestmentThesisRepository(db);
        final tId = await thesisRepo.createThesis(
          instrumentId: instId,
          title: 'Digital Transformation Leader',
          summary: 'Durable enterprise IT demand.',
        );
        await thesisRepo.updateStatus(
          thesisId: tId,
          newStatus: ThesisStatus.active,
          reason: 'Validated quarterly margins.',
        );

        // Manual portfolio with multiple purchases + partial sale
        final pfRepo = PortfolioResearchRepository(db);
        final pfId = await pfRepo.createPortfolio(name: 'Core Research');
        await pfRepo.recordTransaction(
          portfolioId: pfId,
          instrumentId: instId,
          transactionType: 'BUY',
          tradeDate: '2026-01-01',
          quantity: 10,
          price: 3000,
        );
        await pfRepo.recordTransaction(
          portfolioId: pfId,
          instrumentId: instId,
          transactionType: 'BUY',
          tradeDate: '2026-01-02',
          quantity: 10,
          price: 3400,
        );
        await pfRepo.recordTransaction(
          portfolioId: pfId,
          instrumentId: instId,
          transactionType: 'SELL',
          tradeDate: '2026-01-03',
          quantity: 5,
          price: 3800,
        );

        // Reopen SQLite file
        await db.close();
        db = AppDatabase(NativeDatabase(dbFile));

        final strategies = await ScreeningStrategyRepository(
          db,
        ).listStrategies();
        expect(strategies.length, 2);

        final theses = await InvestmentThesisRepository(db).listTheses();
        expect(theses.single.status, ThesisStatus.active);
        expect(theses.single.updates.length, 2);

        final portfolios = await PortfolioResearchRepository(
          db,
        ).loadPortfolios();
        final pf = portfolios.single;
        expect(pf.positions.single.quantity, 15);
        expect(pf.positions.single.avgPurchasePrice, 3200);
        expect(pf.totalInvestedValue, 48000);
        expect(pf.totalMarketValue, 60000);
        expect(pf.totalUnrealizedPnl, 12000);
        expect(pf.totalUnrealizedReturnPct, 25.0);
        expect(pf.sectorAllocationPct['Information Technology'], 100.0);

        // Advanced screener runs cleanly on persisted DB
        final screenPage = await ScreenerRepository(
          db,
        ).screenAdvanced(const AdvancedScreenerQuery(searchQuery: 'TCS'));
        expect(screenPage.totalMatches, 1);

        await db.close();
      },
    );
  });
}
