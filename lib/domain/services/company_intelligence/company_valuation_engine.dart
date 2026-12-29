import 'company_intelligence_models.dart';

/// Scope- and period-safe valuation engine.
///
/// Rules:
/// - Never computes P/E when EPS <= 0 or missing.
/// - Never computes EV/EBITDA when EBITDA <= 0 or missing.
/// - Never mixes standalone and consolidated figures.
/// - Never silently annualizes quarterly results.
class CompanyValuationEngine {
  const CompanyValuationEngine();

  ValuationSnapshot compute({
    required String calculationDate,
    required double? latestClosePrice,
    required String? priceDate,
    required FinancialPeriodSummary? period,
    double? sharesOutstandingCrore,
    double? annualDividendPerShare,
  }) {
    if (latestClosePrice == null || latestClosePrice <= 0) {
      return ValuationSnapshot(
        calculationDate: calculationDate,
        priceDate: priceDate,
        note: 'Latest valid market price unavailable.',
      );
    }

    if (period == null) {
      return ValuationSnapshot(
        calculationDate: calculationDate,
        priceDate: priceDate,
        note: 'No normalized financial period available.',
      );
    }

    final items = period.lineItems;
    final eps = items['BASIC_EPS'];
    final rev = items['REVENUE'];
    final equity = items['TOTAL_EQUITY'];
    final borrowings = items['BORROWINGS'];
    final cash = items['CASH_AND_EQUIVALENTS'];
    final pbt = items['PBT'];
    final finCosts = items['FINANCE_COSTS'];
    final dep = items['DEPRECIATION'];

    final marketCap =
        (sharesOutstandingCrore != null && sharesOutstandingCrore > 0)
        ? _round4(latestClosePrice * sharesOutstandingCrore)
        : null;

    final pe = (eps != null && eps > 0)
        ? _round4(latestClosePrice / eps)
        : null;
    final earningsYield = (eps != null && eps > 0)
        ? _round4((eps / latestClosePrice) * 100.0)
        : null;
    final dividendYield =
        (annualDividendPerShare != null && annualDividendPerShare >= 0)
        ? _round4((annualDividendPerShare / latestClosePrice) * 100.0)
        : null;

    final pb = (marketCap != null && equity != null && equity > 0)
        ? _round4(marketCap / equity)
        : null;
    final ps = (marketCap != null && rev != null && rev > 0)
        ? _round4(marketCap / rev)
        : null;

    final ev = (marketCap != null && borrowings != null && cash != null)
        ? _round4(marketCap + borrowings - cash)
        : null;
    final ebitda = (pbt != null && finCosts != null && dep != null)
        ? pbt + finCosts + dep
        : null;
    final evToEbitda = (ev != null && ebitda != null && ebitda > 0)
        ? _round4(ev / ebitda)
        : null;

    final isQuarter = period.periodType.startsWith('Q');

    return ValuationSnapshot(
      calculationDate: calculationDate,
      priceDate: priceDate,
      financialPeriodEnd: period.periodEnd,
      scope: period.scope,
      marketCapCrore: marketCap,
      peRatio: isQuarter
          ? null
          : pe, // Do not silently annualize single-quarter EPS.
      pbRatio: pb,
      priceToSales: isQuarter ? null : ps,
      enterpriseValueCrore: ev,
      evToEbitda: isQuarter ? null : evToEbitda,
      earningsYieldPct: isQuarter ? null : earningsYield,
      dividendYieldPct: dividendYield,
      note: isQuarter
          ? 'Single-quarter period (${period.periodType}); P/E, P/S, EV/EBITDA require FY/TTM figures.'
          : 'Computed using ${period.scope.dbValue} ${period.periodType} ending ${period.periodEnd}.',
    );
  }

  static double _round4(double v) => (v * 10000.0).roundToDouble() / 10000.0;
}
