import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/core/database/app_database.dart';
import 'package:money_talks/core/theme/app_theme.dart';
import 'package:money_talks/data/adapters/models/financial_statement_model.dart';
import 'package:money_talks/data/repositories/company_intelligence_repository.dart';
import 'package:money_talks/domain/services/company_intelligence/company_data_quality_service.dart';
import 'package:money_talks/domain/services/company_intelligence/company_financial_analyzer.dart';
import 'package:money_talks/domain/services/company_intelligence/company_intelligence_models.dart';
import 'package:money_talks/domain/services/company_intelligence/company_research_summary_service.dart';
import 'package:money_talks/domain/services/company_intelligence/company_valuation_engine.dart';
import 'package:money_talks/features/company/presentation/company_detail_screen.dart';
import 'package:money_talks/features/company/providers/company_providers.dart';

FinancialPeriodSummary _fyPeriod({
  required double rev,
  required double pat,
  required double eps,
  FinancialScope scope = FinancialScope.consolidated,
  String periodType = 'FY',
}) {
  return FinancialPeriodSummary(
    periodId: 1,
    periodEnd: '2025-03-31',
    periodType: periodType,
    scope: scope,
    currency: 'INR',
    unit: 'CRORE',
    isAudited: true,
    source: 'test_fixture',
    lineItems: {
      'REVENUE': rev,
      'PBT': pat * 1.25,
      'FINANCE_COSTS': 10,
      'DEPRECIATION': 20,
      'PAT': pat,
      'BASIC_EPS': eps,
      'TOTAL_ASSETS': 1000,
      'TOTAL_EQUITY': 500,
      'TOTAL_EQUITY_LIABILITIES': 1000,
      'BORROWINGS': 100,
      'CASH_AND_EQUIVALENTS': 50,
      'OCF': 120,
      'CAPEX': 40,
    },
  );
}

void main() {
  const analyzer = CompanyFinancialAnalyzer();
  const valuation = CompanyValuationEngine();
  const summarySvc = CompanyResearchSummaryService();
  const qualitySvc = CompanyDataQualityService();

  test('Profitability, balance sheet, and cash flow calculations', () {
    final p = _fyPeriod(rev: 500, pat: 100, eps: 20);
    final prof = analyzer.analyzeProfitability(p);
    expect(prof.netProfitMarginPct, 20.0);
    expect(prof.roePct, 20.0); // 100 / 500 * 100
    expect(prof.interestCoverage, 13.5); // (125+10)/10

    final bs = analyzer.analyzeBalanceSheet(p);
    expect(bs.debtToEquity, 0.2); // 100/500
    expect(bs.netDebt, 50.0); // 100-50
    expect(bs.cashToDebt, 0.5); // 50/100

    final cf = analyzer.analyzeCashFlow(p);
    expect(cf.freeCashFlow, 80.0); // 120 - 40
    expect(cf.ocfToPatRatio, 1.2); // 120 / 100
    expect(cf.cashConversionPct, 120.0);
  });

  test('Growth guards reject incompatible scope or period types', () {
    final fyCons = _fyPeriod(rev: 600, pat: 120, eps: 24);
    final fyStandalone = _fyPeriod(
      rev: 400,
      pat: 80,
      eps: 16,
      scope: FinancialScope.standalone,
    );
    expect(
      analyzer.revenueGrowthPct(current: fyCons, previous: fyStandalone),
      isNull,
    );
    final prevCons = _fyPeriod(rev: 500, pat: 100, eps: 20);
    expect(
      analyzer.revenueGrowthPct(current: fyCons, previous: prevCons),
      20.0,
    );
  });

  test(
    'Valuation guards negative EPS and does not annualize single quarters',
    () {
      final fy = _fyPeriod(rev: 500, pat: 100, eps: 20);
      final vFy = valuation.compute(
        calculationDate: '2026-12-29',
        latestClosePrice: 400,
        priceDate: '2026-12-29',
        period: fy,
        sharesOutstandingCrore: 5,
      );
      expect(vFy.peRatio, 20.0); // 400 / 20
      expect(vFy.marketCapCrore, 2000.0);
      expect(vFy.enterpriseValueCrore, 2050.0); // 2000 + 100 - 50
      expect(vFy.pbRatio, 4.0); // 2000 / 500

      final lossFy = _fyPeriod(rev: 500, pat: -20, eps: -4);
      final vLoss = valuation.compute(
        calculationDate: '2026-12-29',
        latestClosePrice: 400,
        priceDate: '2026-12-29',
        period: lossFy,
      );
      expect(vLoss.peRatio, isNull);

      final q3 = _fyPeriod(rev: 125, pat: 25, eps: 5, periodType: 'Q3');
      final vQ3 = valuation.compute(
        calculationDate: '2026-12-29',
        latestClosePrice: 400,
        priceDate: '2026-12-29',
        period: q3,
      );
      expect(vQ3.peRatio, isNull);
    },
  );

  test(
    'Deterministic research summary detects strengths, risks, and data gaps',
    () {
      const profile = CompanyProfileData(
        instrumentId: 1,
        symbol: 'ALPHA',
        name: 'Alpha Ltd',
        exchange: 'NSE',
        latestClose: 400,
      );
      final fy = _fyPeriod(rev: 500, pat: 100, eps: 20);
      final summary = summarySvc.build(
        profile: profile,
        latestPeriod: fy,
        revenueGrowthPct: 18.0,
        patGrowthPct: -5.0,
        profitability: analyzer.analyzeProfitability(fy),
        balanceSheet: analyzer.analyzeBalanceSheet(fy),
        cashFlow: analyzer.analyzeCashFlow(fy),
      );
      expect(
        summary.strengths.any((o) => o.text.contains('Revenue increased')),
        isTrue,
      );
      expect(
        summary.risks.any((o) => o.text.contains('despite revenue growth')),
        isTrue,
      );

      final q = qualitySvc.evaluate(
        priceSessionCount: 10,
        financialPeriodCount: 1,
        eventCount: 0,
        newsCount: 0,
        latestPriceDate: '2026-12-29',
        now: DateTime.utc(2026, 12, 29),
      );
      expect(q.status, CompanyDataQualityStatus.partial);
    },
  );

  test('Local research notes CRUD persists in Drift SQLite', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = CompanyIntelligenceRepository(db);

    final instId = await db
        .into(db.instruments)
        .insert(
          InstrumentsCompanion.insert(
            exchange: 'NSE',
            symbol: 'TCS',
            name: 'TCS Ltd',
            instrumentType: 'EQUITY',
            source: 'test',
            fetchedAt: DateTime.utc(2026, 12, 29),
          ),
        );

    final noteId = await repo.createNote(
      instrumentId: instId,
      title: 'Initial Thesis',
      body: 'Steady margins.',
    );
    await repo.updateNote(
      noteId: noteId,
      title: 'Updated Thesis',
      body: 'Watching Q4 bookings.',
    );
    var rows = await db.select(db.researchNotes).get();
    expect(rows.length, 1);
    expect(rows.first.title, 'Updated Thesis');

    await repo.deleteNote(noteId);
    rows = await db.select(db.researchNotes).get();
    expect(rows, isEmpty);
  });

  testWidgets(
    'CompanyDetailScreen shows honest not-found state when unstored',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            companyWorkspaceProvider(
              'UNKNOWN',
            ).overrideWith((ref) async => null),
          ],
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const CompanyDetailScreen(symbol: 'UNKNOWN'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('UNKNOWN Not Found'), findsOneWidget);
    },
  );
}
