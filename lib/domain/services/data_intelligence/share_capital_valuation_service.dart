/// Share count provenance model distinguishing directly reported vs derived counts.
class ShareCapitalSnapshot {
  const ShareCapitalSnapshot({
    required this.symbol,
    required this.effectiveDate,
    required this.faceValue,
    required this.paidUpCapitalCrore,
    this.reportedOutstandingSharesCrore,
  });

  final String symbol;
  final String effectiveDate;
  final double faceValue;
  final double paidUpCapitalCrore;
  final double? reportedOutstandingSharesCrore;

  /// Derived issued equity shares (in Crore) when only paid-up capital & face value exist.
  double? get derivedIssuedSharesCrore {
    if (faceValue <= 0 || paidUpCapitalCrore <= 0) return null;
    return ((paidUpCapitalCrore / faceValue) * 10000).roundToDouble() / 10000;
  }

  double? get effectiveSharesCrore =>
      reportedOutstandingSharesCrore ?? derivedIssuedSharesCrore;

  bool get isDerived => reportedOutstandingSharesCrore == null;
}

/// Phase 7 enhanced valuation calculator with TTM & FCF yield support.
abstract final class Phase7ValuationCalculator {
  static double? marketCapCrore({
    required double? price,
    required double? sharesCrore,
  }) {
    if (price == null ||
        sharesCrore == null ||
        price <= 0 ||
        sharesCrore <= 0) {
      return null;
    }
    return ((price * sharesCrore) * 10000).roundToDouble() / 10000;
  }

  /// Computes TTM sum ONLY when exactly 4 compatible quarterly values are present.
  static double? ttmSum(List<double?> quarters) {
    if (quarters.length != 4 || quarters.any((q) => q == null || !q.isFinite)) {
      return null;
    }
    return ((quarters.fold<double>(0, (s, q) => s + q!)) * 10000)
            .roundToDouble() /
        10000;
  }

  static double? fcfYieldPct({
    required double? freeCashFlowCrore,
    required double? marketCapCrore,
  }) {
    if (freeCashFlowCrore == null ||
        marketCapCrore == null ||
        marketCapCrore <= 0) {
      return null;
    }
    return ((freeCashFlowCrore / marketCapCrore) * 100.0 * 10000)
            .roundToDouble() /
        10000;
  }
}
