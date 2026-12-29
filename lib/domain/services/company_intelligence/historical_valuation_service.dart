import '../../../data/adapters/models/financial_statement_model.dart';

class HistoricalPricePoint {
  const HistoricalPricePoint({required this.tradeDate, required this.close});

  final String tradeDate; // ISO YYYY-MM-DD
  final double close;
}

class PointInTimeFinancialPoint {
  const PointInTimeFinancialPoint({
    required this.periodEnd,
    required this.effectiveAvailableDate,
    required this.scope,
    this.eps,
    this.bookValuePerShare,
    this.revenuePerShare,
  });

  final String periodEnd; // ISO YYYY-MM-DD
  /// Verified date on which this filing became publicly available (ISO YYYY-MM-DD).
  /// `null` means availability date is unknown; such filings are strictly excluded
  /// from point-in-time historical valuation to prevent look-ahead bias.
  final String? effectiveAvailableDate;
  final FinancialScope scope;
  final double? eps;
  final double? bookValuePerShare;
  final double? revenuePerShare;
}

class HistoricalValuationPoint {
  const HistoricalValuationPoint({
    required this.tradeDate,
    required this.close,
    this.pe,
    this.pb,
    this.ps,
    this.sourcePeriodEnd,
  });

  final String tradeDate;
  final double close;
  final double? pe;
  final double? pb;
  final double? ps;
  final String? sourcePeriodEnd;
}

class ValuationDistributionStats {
  const ValuationDistributionStats({
    required this.observationCount,
    this.current,
    this.min,
    this.p25,
    this.median,
    this.p75,
    this.max,
    this.currentPercentile,
  });

  final int observationCount;
  final double? current;
  final double? min;
  final double? p25;
  final double? median;
  final double? p75;
  final double? max;
  final double? currentPercentile; // 0..100
}

class HistoricalValuationResult {
  const HistoricalValuationResult({
    required this.series,
    required this.peStats,
    required this.pbStats,
    required this.psStats,
    this.scope,
    this.excludedUnverifiedCount = 0,
    this.note,
  });

  final List<HistoricalValuationPoint> series;
  final ValuationDistributionStats peStats;
  final ValuationDistributionStats pbStats;
  final ValuationDistributionStats psStats;
  final FinancialScope? scope;

  /// Count of filings excluded because `effectiveAvailableDate` was null/empty.
  final int excludedUnverifiedCount;
  final String? note;
}

/// Pure-Dart point-in-time historical valuation analyzer (zero look-ahead bias).
class HistoricalValuationService {
  const HistoricalValuationService();

  HistoricalValuationResult compute({
    required List<HistoricalPricePoint> prices,
    required List<PointInTimeFinancialPoint> financials,
    FinancialScope? preferredScope,
  }) {
    if (prices.isEmpty || financials.isEmpty) {
      return HistoricalValuationResult(
        series: const [],
        peStats: const ValuationDistributionStats(observationCount: 0),
        pbStats: const ValuationDistributionStats(observationCount: 0),
        psStats: const ValuationDistributionStats(observationCount: 0),
        scope: preferredScope,
        note:
            'Insufficient price or financial history for historical valuation.',
      );
    }

    final sortedPrices = [...prices]
      ..sort((a, b) => a.tradeDate.compareTo(b.tradeDate));

    final targetScope = preferredScope ?? financials.first.scope;
    final scopeCandidates = financials
        .where((f) => f.scope == targetScope)
        .toList();
    final verifiedCandidates = scopeCandidates
        .where(
          (f) =>
              f.effectiveAvailableDate != null &&
              f.effectiveAvailableDate!.trim().isNotEmpty,
        )
        .toList();
    final excludedUnverified =
        scopeCandidates.length - verifiedCandidates.length;

    if (verifiedCandidates.isEmpty) {
      return HistoricalValuationResult(
        series: const [],
        peStats: const ValuationDistributionStats(observationCount: 0),
        pbStats: const ValuationDistributionStats(observationCount: 0),
        psStats: const ValuationDistributionStats(observationCount: 0),
        scope: targetScope,
        excludedUnverifiedCount: excludedUnverified,
        note:
            'Unavailable: verified filing/publication dates are required for point-in-time valuation '
            '(periodEnd is never substituted to prevent look-ahead bias).',
      );
    }

    final scopedFinancials = verifiedCandidates
      ..sort((a, b) {
        final byAvail = a.effectiveAvailableDate!.compareTo(
          b.effectiveAvailableDate!,
        );
        if (byAvail != 0) return byAvail;
        return a.periodEnd.compareTo(b.periodEnd);
      });

    final series = <HistoricalValuationPoint>[];
    final peValues = <double>[];
    final pbValues = <double>[];
    final psValues = <double>[];

    for (final p in sortedPrices) {
      // Strictly select only filings verified available on or before p.tradeDate.
      PointInTimeFinancialPoint? active;
      for (final f in scopedFinancials) {
        if (f.effectiveAvailableDate!.compareTo(p.tradeDate) <= 0) {
          active = f;
        } else {
          break;
        }
      }

      double? pe;
      double? pb;
      double? ps;
      if (active != null && p.close > 0) {
        if (active.eps != null && active.eps! > 0) {
          pe = _round2(p.close / active.eps!);
          peValues.add(pe);
        }
        if (active.bookValuePerShare != null && active.bookValuePerShare! > 0) {
          pb = _round2(p.close / active.bookValuePerShare!);
          pbValues.add(pb);
        }
        if (active.revenuePerShare != null && active.revenuePerShare! > 0) {
          ps = _round2(p.close / active.revenuePerShare!);
          psValues.add(ps);
        }
      }

      series.add(
        HistoricalValuationPoint(
          tradeDate: p.tradeDate,
          close: p.close,
          pe: pe,
          pb: pb,
          ps: ps,
          sourcePeriodEnd: active?.periodEnd,
        ),
      );
    }

    return HistoricalValuationResult(
      series: series,
      peStats: _stats(peValues),
      pbStats: _stats(pbValues),
      psStats: _stats(psValues),
      scope: targetScope,
      excludedUnverifiedCount: excludedUnverified,
      note: excludedUnverified > 0
          ? 'Point-in-time calculation: excluded $excludedUnverified filing(s) with unverified availability dates.'
          : 'Point-in-time calculation: uses only filings available on or before each trading date.',
    );
  }

  ValuationDistributionStats _stats(List<double> values) {
    if (values.isEmpty) {
      return const ValuationDistributionStats(observationCount: 0);
    }
    final current = values.last;
    final sorted = [...values]..sort();
    final lessOrEqual = sorted.where((v) => v <= current).length;
    final percentile = _round2((lessOrEqual / sorted.length) * 100.0);

    return ValuationDistributionStats(
      observationCount: sorted.length,
      current: current,
      min: sorted.first,
      p25: _quantile(sorted, 0.25),
      median: _quantile(sorted, 0.50),
      p75: _quantile(sorted, 0.75),
      max: sorted.last,
      currentPercentile: percentile,
    );
  }

  double _quantile(List<double> sorted, double q) {
    if (sorted.length == 1) return sorted.first;
    final pos = (sorted.length - 1) * q;
    final base = pos.floor();
    final rest = pos - base;
    if (base + 1 < sorted.length) {
      return _round2(sorted[base] + rest * (sorted[base + 1] - sorted[base]));
    }
    return sorted[base];
  }

  double _round2(double v) => (v * 100.0).roundToDouble() / 100.0;
}
