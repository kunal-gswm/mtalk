/// Reporting scope for financial statements (never mixed).
enum FinancialScope {
  standalone('STANDALONE'),
  consolidated('CONSOLIDATED');

  const FinancialScope(this.dbValue);
  final String dbValue;
}

/// Reporting period types (never mixed).
enum FinancialPeriodType {
  q1('Q1'),
  q2('Q2'),
  q3('Q3'),
  q4('Q4'),
  h1('H1'),
  fy('FY'),
  ttm('TTM');

  const FinancialPeriodType(this.dbValue);
  final String dbValue;
}

/// Financial unit scales (explicitly preserved; never assumed interchangeable).
enum FinancialUnitScale {
  actual('ACTUAL', 1.0),
  lakh('LAKH', 100000.0),
  crore('CRORE', 10000000.0);

  const FinancialUnitScale(this.dbValue, this.multiplierToInr);
  final String dbValue;
  final double multiplierToInr;

  /// Converts [value] from this unit to [target] unit explicitly.
  double convertTo(double value, FinancialUnitScale target) {
    return (value * multiplierToInr) / target.multiplierToInr;
  }
}

/// Normalized financial statement period containing explicit line items.
class NormalizedFinancialStatement {
  const NormalizedFinancialStatement({
    required this.symbol,
    required this.periodEnd,
    required this.periodType,
    required this.scope,
    required this.currency,
    required this.unit,
    required this.source,
    required this.fetchedAt,
    required this.lineItems,
    this.periodStart,
    this.isAudited = false,
  });

  final String symbol;
  final String? periodStart; // ISO YYYY-MM-DD
  final String periodEnd; // ISO YYYY-MM-DD
  final FinancialPeriodType periodType;
  final FinancialScope scope;
  final String currency; // e.g., 'INR'
  final FinancialUnitScale unit;
  final bool isAudited;
  final String source;
  final DateTime fetchedAt;

  /// Line items keyed by canonical code (e.g., `REVENUE`, `EBITDA`, `PAT`, `EPS`).
  final List<FinancialLineItemInput> lineItems;
}

class FinancialLineItemInput {
  const FinancialLineItemInput({
    required this.statementType, // PNL, BALANCE_SHEET, CASH_FLOW
    required this.lineCode,
    required this.displayLabel,
    required this.value,
  });

  final String statementType;
  final String lineCode;
  final String displayLabel;
  final double value;
}

/// Pure-Dart derived fundamental ratio calculators with explicit null safety.
/// Returns `null` when inputs are missing, non-finite, or incomparable.
abstract final class FundamentalRatiosCalculator {
  static double? growthPct({required double? current, required double? prior}) {
    if (current == null ||
        prior == null ||
        !current.isFinite ||
        !prior.isFinite) {
      return null;
    }
    if (prior <= 0) {
      return null; // Avoid misleading sign flips on negative base.
    }
    return (((current / prior) - 1.0) * 100.0 * 10000).roundToDouble() / 10000;
  }

  static double? marginPct({
    required double? numerator,
    required double? revenue,
  }) {
    if (numerator == null ||
        revenue == null ||
        !numerator.isFinite ||
        !revenue.isFinite ||
        revenue <= 0) {
      return null;
    }
    return ((numerator / revenue) * 100.0 * 10000).roundToDouble() / 10000;
  }

  static double? debtToEquity({
    required double? totalBorrowings,
    required double? totalEquity,
  }) {
    if (totalBorrowings == null ||
        totalEquity == null ||
        !totalBorrowings.isFinite ||
        !totalEquity.isFinite ||
        totalEquity <= 0) {
      return null;
    }
    return ((totalBorrowings / totalEquity) * 10000).roundToDouble() / 10000;
  }

  /// ROE (%) = `PAT / Average (or Ending) Equity * 100`.
  static double? roePct({required double? pat, required double? equity}) {
    if (pat == null ||
        equity == null ||
        !pat.isFinite ||
        !equity.isFinite ||
        equity <= 0) {
      return null;
    }
    return ((pat / equity) * 100.0 * 10000).roundToDouble() / 10000;
  }

  /// ROCE (%) = `EBIT / Capital Employed * 100`.
  static double? rocePct({
    required double? ebit,
    required double? capitalEmployed,
  }) {
    if (ebit == null ||
        capitalEmployed == null ||
        !ebit.isFinite ||
        !capitalEmployed.isFinite ||
        capitalEmployed <= 0) {
      return null;
    }
    return ((ebit / capitalEmployed) * 100.0 * 10000).roundToDouble() / 10000;
  }
}
