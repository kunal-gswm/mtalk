import '../../../data/adapters/models/financial_statement_model.dart';
import 'company_intelligence_models.dart';

/// Pure-Dart analyzer computing profitability, balance-sheet, and cash-flow
/// diagnostics from normalized XBRL financial statements.
class CompanyFinancialAnalyzer {
  const CompanyFinancialAnalyzer();

  ProfitabilitySnapshot analyzeProfitability(FinancialPeriodSummary period) {
    final items = period.lineItems;
    final rev = items['REVENUE'];
    final pbt = items['PBT'];
    final finCosts = items['FINANCE_COSTS'];
    final dep = items['DEPRECIATION'];
    final pat = items['PAT'];
    final equity = items['TOTAL_EQUITY'];
    final assets = items['TOTAL_ASSETS'];
    final borrowings = items['BORROWINGS'] ?? 0.0;

    final ebit = (pbt != null && finCosts != null) ? pbt + finCosts : null;
    final ebitda = (ebit != null && dep != null) ? ebit + dep : null;

    final capEmployed = (equity != null) ? equity + borrowings : null;

    return ProfitabilitySnapshot(
      ebitdaMarginPct: FundamentalRatiosCalculator.marginPct(
        numerator: ebitda,
        revenue: rev,
      ),
      operatingMarginPct: FundamentalRatiosCalculator.marginPct(
        numerator: ebit,
        revenue: rev,
      ),
      netProfitMarginPct: FundamentalRatiosCalculator.marginPct(
        numerator: pat,
        revenue: rev,
      ),
      roePct: FundamentalRatiosCalculator.roePct(pat: pat, equity: equity),
      rocePct: FundamentalRatiosCalculator.rocePct(
        ebit: ebit,
        capitalEmployed: capEmployed,
      ),
      roaPct: FundamentalRatiosCalculator.marginPct(
        numerator: pat,
        revenue: assets,
      ),
      assetTurnover: (rev != null && assets != null && assets > 0)
          ? _round4(rev / assets)
          : null,
      interestCoverage: (ebit != null && finCosts != null && finCosts > 0)
          ? _round4(ebit / finCosts)
          : null,
      usesClosingBalanceApproximation: true,
    );
  }

  BalanceSheetSnapshot analyzeBalanceSheet(FinancialPeriodSummary period) {
    final items = period.lineItems;
    final assets = items['TOTAL_ASSETS'];
    final equity = items['TOTAL_EQUITY'];
    final eqLiab = items['TOTAL_EQUITY_LIABILITIES'];
    final borrowings = items['BORROWINGS'];
    final cash = items['CASH_AND_EQUIVALENTS'];
    final investments = items['INVESTMENTS'];
    final inventories = items['INVENTORIES'];
    final receivables = items['TRADE_RECEIVABLES'];
    final payables = items['TRADE_PAYABLES'];

    final liabilities = (eqLiab != null && equity != null)
        ? _round4(eqLiab - equity)
        : null;
    final netDebt = (borrowings != null && cash != null)
        ? _round4(borrowings - cash)
        : null;
    final cashToDebt = (cash != null && borrowings != null && borrowings > 0)
        ? _round4(cash / borrowings)
        : null;

    return BalanceSheetSnapshot(
      totalAssets: assets,
      totalEquity: equity,
      totalLiabilities: liabilities,
      borrowings: borrowings,
      cashAndEquivalents: cash,
      investments: investments,
      inventories: inventories,
      tradeReceivables: receivables,
      tradePayables: payables,
      debtToEquity: FundamentalRatiosCalculator.debtToEquity(
        totalBorrowings: borrowings,
        totalEquity: equity,
      ),
      netDebt: netDebt,
      cashToDebt: cashToDebt,
      workingCapital:
          (receivables != null && inventories != null && payables != null)
          ? _round4(receivables + inventories - payables)
          : null,
    );
  }

  CashFlowSnapshot analyzeCashFlow(FinancialPeriodSummary period) {
    final items = period.lineItems;
    final ocf = items['OCF'];
    final icf = items['ICF'];
    final fcfFin = items['FCF'];
    final capex = items['CAPEX'];
    final pat = items['PAT'];

    final freeCashFlow = (ocf != null && capex != null)
        ? _round4(ocf - capex.abs())
        : null;
    final ocfToPat = (ocf != null && pat != null && pat > 0)
        ? _round4(ocf / pat)
        : null;
    final conversionPct = ocfToPat != null ? _round4(ocfToPat * 100.0) : null;

    return CashFlowSnapshot(
      operatingCashFlow: ocf,
      investingCashFlow: icf,
      financingCashFlow: fcfFin,
      capex: capex,
      freeCashFlow: freeCashFlow,
      ocfToPatRatio: ocfToPat,
      cashConversionPct: conversionPct,
      hasNegativeOcf: ocf != null && ocf < 0,
    );
  }

  double? revenueGrowthPct({
    required FinancialPeriodSummary current,
    required FinancialPeriodSummary previous,
  }) {
    if (current.scope != previous.scope ||
        current.periodType != previous.periodType) {
      return null; // Never compare incompatible scopes or period types.
    }
    return FundamentalRatiosCalculator.growthPct(
      current: current.lineItems['REVENUE'],
      prior: previous.lineItems['REVENUE'],
    );
  }

  double? patGrowthPct({
    required FinancialPeriodSummary current,
    required FinancialPeriodSummary previous,
  }) {
    if (current.scope != previous.scope ||
        current.periodType != previous.periodType) {
      return null;
    }
    return FundamentalRatiosCalculator.growthPct(
      current: current.lineItems['PAT'],
      prior: previous.lineItems['PAT'],
    );
  }

  static double _round4(double v) => (v * 10000.0).roundToDouble() / 10000.0;
}
