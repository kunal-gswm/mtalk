import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/core/database/app_database.dart';
import 'package:money_talks/data/repositories/investment_thesis_repository.dart';
import 'package:money_talks/data/repositories/portfolio_research_repository.dart';
import 'package:money_talks/data/repositories/screener_repository.dart';
import 'package:money_talks/domain/services/screener/screener_models.dart';

void main() {
  test(
    'Screener computes persisted valuation/growth metrics and leaves unsupported ones null',
    () async {
      final now = DateTime.now().toUtc();
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(() => db.close());

      final instId = await db
          .into(db.instruments)
          .insert(
            InstrumentsCompanion.insert(
              exchange: 'NSE',
              symbol: 'ACME',
              name: 'Acme Industries',
              instrumentType: 'EQUITY',
              source: 'test_fixture',
              fetchedAt: now,
            ),
          );
      await db
          .into(db.dailyPrices)
          .insert(
            DailyPricesCompanion.insert(
              instrumentId: instId,
              tradeDate: '2026-04-01',
              open: 195,
              high: 205,
              low: 194,
              close: 200,
              volume: 50000,
              source: 'test_fixture',
              fetchedAt: now,
            ),
          );
      await db
          .into(db.shareCapitalHistory)
          .insert(
            ShareCapitalHistoryCompanion.insert(
              instrumentId: instId,
              effectiveDate: '2026-03-31',
              outstandingShares: const Value(
                10.0,
              ), // 10 Cr shares -> MCap = 2000 Cr
              source: 'test_fixture',
              retrievalTimestamp: now,
            ),
          );

      final fpPrev = await db
          .into(db.financialPeriods)
          .insert(
            FinancialPeriodsCompanion.insert(
              instrumentId: instId,
              periodEnd: '2025-03-31',
              periodType: 'ANNUAL',
              scope: 'CONSOLIDATED',
              source: 'test_fixture',
              fetchedAt: now,
            ),
          );
      for (final row in [
        ('REVENUE', 800.0),
        ('PBT', 100.0),
        ('FINANCE_COSTS', 10.0),
        ('DEPRECIATION', 10.0),
        ('BASIC_EPS', 8.0),
      ]) {
        await db
            .into(db.financialLineItems)
            .insert(
              FinancialLineItemsCompanion.insert(
                periodId: fpPrev,
                lineCode: row.$1,
                displayLabel: row.$1,
                statementType: 'INCOME',
                value: row.$2,
                source: 'test_fixture',
                fetchedAt: now,
              ),
            );
      }

      final fpCur = await db
          .into(db.financialPeriods)
          .insert(
            FinancialPeriodsCompanion.insert(
              instrumentId: instId,
              periodEnd: '2026-03-31',
              periodType: 'ANNUAL',
              scope: 'CONSOLIDATED',
              source: 'test_fixture',
              fetchedAt: now,
            ),
          );
      for (final row in [
        ('REVENUE', 'INCOME', 1000.0),
        ('PBT', 'INCOME', 120.0),
        ('FINANCE_COSTS', 'INCOME', 15.0),
        ('DEPRECIATION', 'INCOME', 15.0), // EBITDA = 150
        ('BASIC_EPS', 'INCOME', 10.0), // P/E = 200/10 = 20
        ('TOTAL_EQUITY', 'BALANCE_SHEET', 1000.0), // P/B = 2000/1000 = 2
        ('BORROWINGS', 'BALANCE_SHEET', 200.0),
        (
          'CASH_AND_EQUIVALENTS',
          'BALANCE_SHEET',
          100.0,
        ), // EV = 2100, EV/EBITDA = 14
        ('OCF', 'CASH_FLOW', 180.0),
        ('CAPEX', 'CASH_FLOW', 80.0), // FCF = 100 -> FCF Yield = 5%
      ]) {
        await db
            .into(db.financialLineItems)
            .insert(
              FinancialLineItemsCompanion.insert(
                periodId: fpCur,
                lineCode: row.$1,
                displayLabel: row.$1,
                statementType: row.$2,
                value: row.$3,
                source: 'test_fixture',
                fetchedAt: now,
              ),
            );
      }

      final page = await ScreenerRepository(db).screenAdvanced(
        const AdvancedScreenerQuery(
          conditions: [
            ScreenerCondition(metric: ScreenerMetric.pe, max: 25),
            ScreenerCondition(metric: ScreenerMetric.fcfYield, min: 4),
          ],
        ),
      );
      expect(page.totalMatches, 1);
      final acme = page.items.single;
      expect(acme.valueOf(ScreenerMetric.marketCap), 2000.0);
      expect(acme.valueOf(ScreenerMetric.pe), 20.0);
      expect(acme.valueOf(ScreenerMetric.pb), 2.0);
      expect(acme.valueOf(ScreenerMetric.ps), 2.0);
      expect(acme.valueOf(ScreenerMetric.evToEbitda), 14.0);
      expect(acme.valueOf(ScreenerMetric.earningsYield), 5.0);
      expect(acme.valueOf(ScreenerMetric.fcfYield), 5.0);
      expect(acme.valueOf(ScreenerMetric.ebitdaGrowth), 25.0);
      expect(acme.valueOf(ScreenerMetric.epsGrowth), 25.0);

      // Unsupported metrics MUST remain null
      expect(acme.valueOf(ScreenerMetric.revenueCagr3y), isNull);
      expect(acme.valueOf(ScreenerMetric.revenueCagr5y), isNull);
      expect(acme.valueOf(ScreenerMetric.dividendYield), isNull);
      expect(acme.valueOf(ScreenerMetric.evToEbit), isNull);
      expect(acme.valueOf(ScreenerMetric.rsSector), isNull);
    },
  );

  test(
    'Portfolio realized P&L deducts SELL fees without double-counting unrealized P&L',
    () async {
      final now = DateTime.now().toUtc();
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(() => db.close());

      final instId = await db
          .into(db.instruments)
          .insert(
            InstrumentsCompanion.insert(
              exchange: 'NSE',
              symbol: 'TESTCO',
              name: 'Test Co',
              instrumentType: 'EQUITY',
              source: 'test_fixture',
              fetchedAt: now,
            ),
          );
      await db
          .into(db.dailyPrices)
          .insert(
            DailyPricesCompanion.insert(
              instrumentId: instId,
              tradeDate: '2026-01-10',
              open: 145,
              high: 155,
              low: 144,
              close: 150,
              volume: 1000,
              source: 'test_fixture',
              fetchedAt: now,
            ),
          );

      final repo = PortfolioResearchRepository(db);
      final pfId = await repo.createPortfolio(name: 'Fee Test');

      // BUY 10 @ 100 + 20 fee => invested 1020, avg 102
      await repo.recordTransaction(
        portfolioId: pfId,
        instrumentId: instId,
        transactionType: 'BUY',
        tradeDate: '2026-01-01',
        quantity: 10,
        price: 100,
        fees: 20,
      );
      // SELL 4 @ 140 - 10 fee => net proceeds 550, cost basis sold 408 => realized +142
      // Remaining: 6 shares @ avg 102 => invested 612, MV 900 => unrealized +288
      // Total fees = 30, Total return = 142 + 288 = 430
      await repo.recordTransaction(
        portfolioId: pfId,
        instrumentId: instId,
        transactionType: 'SELL',
        tradeDate: '2026-01-05',
        quantity: 4,
        price: 140,
        fees: 10,
      );

      final pf = (await repo.loadPortfolios()).single;
      expect(pf.positions.single.quantity, 6);
      expect(pf.totalInvestedValue, 612);
      expect(pf.totalMarketValue, 900);
      expect(pf.totalUnrealizedPnl, 288);
      expect(pf.realizedPnl, 142);
      expect(pf.totalFees, 30);
      expect(pf.totalReturn, 430);
    },
  );

  test(
    'Investment thesis archive/filter/history persists across file-backed reopen',
    () async {
      final tempDir = Directory.systemTemp.createTempSync('mt_p92_');
      final dbFile = File('${tempDir.path}/p92.sqlite');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      var db = AppDatabase(NativeDatabase(dbFile));
      final instId = await db
          .into(db.instruments)
          .insert(
            InstrumentsCompanion.insert(
              exchange: 'NSE',
              symbol: 'INFY',
              name: 'Infosys Ltd',
              instrumentType: 'EQUITY',
              source: 'test_fixture',
              fetchedAt: DateTime.now().toUtc(),
            ),
          );
      final repo = InvestmentThesisRepository(db);
      final id = await repo.createThesis(
        instrumentId: instId,
        title: 'AI Services Cycle',
        summary: 'Enterprise adoption thesis',
        nextReviewDate: '2027-01-15',
      );
      await repo.updateStatus(
        thesisId: id,
        newStatus: ThesisStatus.archived,
        reason: 'Completed review cycle',
      );
      await db.close();

      db = AppDatabase(NativeDatabase(dbFile));
      final archived = await InvestmentThesisRepository(
        db,
      ).listTheses(statusFilter: ThesisStatus.archived);
      expect(archived.length, 1);
      expect(archived.single.nextReviewDate, '2027-01-15');
      expect(archived.single.updates.length, 2);
      await db.close();
    },
  );
}
