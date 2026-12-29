import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/data/adapters/models/financial_statement_model.dart';
import 'package:money_talks/domain/services/company_intelligence/company_intelligence_models.dart';
import 'package:money_talks/domain/services/company_intelligence/company_valuation_engine.dart';
import 'package:money_talks/domain/services/company_intelligence/historical_valuation_service.dart';

void main() {
  group('Phase 9.3 — Filing Availability & Point-in-Time Integrity', () {
    const svc = HistoricalValuationService();

    test(
      'Strictly excludes filings with null/empty effectiveAvailableDate (never uses periodEnd)',
      () {
        final res = svc.compute(
          prices: const [
            HistoricalPricePoint(tradeDate: '2026-04-01', close: 200),
            HistoricalPricePoint(tradeDate: '2026-06-01', close: 220),
          ],
          financials: const [
            PointInTimeFinancialPoint(
              periodEnd: '2026-03-31',
              effectiveAvailableDate: null,
              scope: FinancialScope.consolidated,
              eps: 10,
              bookValuePerShare: 50,
              revenuePerShare: 100,
            ),
            PointInTimeFinancialPoint(
              periodEnd: '2025-03-31',
              effectiveAvailableDate: '   ',
              scope: FinancialScope.consolidated,
              eps: 8,
            ),
          ],
        );

        expect(res.series, isEmpty);
        expect(res.peStats.observationCount, 0);
        expect(res.pbStats.observationCount, 0);
        expect(res.psStats.observationCount, 0);
        expect(res.excludedUnverifiedCount, 2);
        expect(res.note, contains('periodEnd is never substituted'));
      },
    );

    test(
      'Uses only verified filings and prevents future filing leakage before publication date',
      () {
        final res = svc.compute(
          prices: const [
            HistoricalPricePoint(tradeDate: '2026-04-15', close: 150),
            HistoricalPricePoint(tradeDate: '2026-05-15', close: 180),
            HistoricalPricePoint(tradeDate: '2026-05-16', close: 200),
          ],
          financials: const [
            PointInTimeFinancialPoint(
              periodEnd: '2026-03-31',
              effectiveAvailableDate:
                  '2026-05-15', // filed 45 days after periodEnd
              scope: FinancialScope.consolidated,
              eps: 10,
              bookValuePerShare: 60,
              revenuePerShare: 100,
            ),
            PointInTimeFinancialPoint(
              periodEnd: '2025-03-31',
              effectiveAvailableDate: null, // unverified -> must be excluded
              scope: FinancialScope.consolidated,
              eps: 5,
            ),
          ],
        );

        expect(res.excludedUnverifiedCount, 1);
        expect(res.series[0].pe, isNull); // Apr 15 < May 15 filing date
        expect(res.series[0].pb, isNull);
        expect(res.series[0].ps, isNull);
        expect(res.series[1].pe, 18.0); // May 15 == filing date
        expect(res.series[1].pb, 3.0);
        expect(res.series[1].ps, 1.8);
        expect(res.series[2].pe, 20.0); // May 16 > filing date
        expect(res.peStats.observationCount, 2);
        expect(res.pbStats.observationCount, 2);
        expect(res.psStats.observationCount, 2);
      },
    );

    test('Rejects non-positive denominators for P/E, P/B, and P/S', () {
      final res = svc.compute(
        prices: const [
          HistoricalPricePoint(tradeDate: '2026-06-01', close: 100),
        ],
        financials: const [
          PointInTimeFinancialPoint(
            periodEnd: '2026-03-31',
            effectiveAvailableDate: '2026-05-10',
            scope: FinancialScope.standalone,
            eps: -2.0,
            bookValuePerShare: 0.0,
            revenuePerShare: -10.0,
          ),
        ],
      );

      expect(res.series.single.pe, isNull);
      expect(res.series.single.pb, isNull);
      expect(res.series.single.ps, isNull);
      expect(res.peStats.observationCount, 0);
    });

    test(
      'CompanyValuationEngine refuses to annualize single-quarter filings',
      () {
        const engine = CompanyValuationEngine();
        final snap = engine.compute(
          calculationDate: '2026-05-20',
          latestClosePrice: 100,
          priceDate: '2026-05-20',
          sharesOutstandingCrore: 10,
          period: const FinancialPeriodSummary(
            periodId: 1,
            periodEnd: '2026-03-31',
            periodType: 'Q4',
            scope: FinancialScope.consolidated,
            currency: 'INR',
            unit: 'CRORE',
            isAudited: false,
            source: 'test_fixture',
            lineItems: {
              'BASIC_EPS': 5.0,
              'REVENUE': 100.0,
              'TOTAL_EQUITY': 500.0,
            },
          ),
        );
        expect(snap.peRatio, isNull);
        expect(snap.priceToSales, isNull);
        expect(snap.evToEbitda, isNull);
        expect(snap.earningsYieldPct, isNull);
        expect(
          snap.pbRatio,
          2.0,
        ); // Balance sheet snapshot metric remains valid
      },
    );
  });
}
