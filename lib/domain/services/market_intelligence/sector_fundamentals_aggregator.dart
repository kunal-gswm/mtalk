import '../../../data/adapters/models/financial_statement_model.dart';
import '../../analytics/models/analytics_result.dart';
import 'market_intelligence_models.dart';

/// Outlier-resistant median fundamental aggregator enforcing strict
/// standalone/consolidated scope and period-type compatibility.
class SectorFundamentalsAggregator {
  const SectorFundamentalsAggregator();

  SectorFundamentalsAggregate aggregate({
    required String groupName,
    required FinancialScope requiredScope,
    required String requiredPeriodType,
    required List<CompanyFundamentalInput> inputs,
  }) {
    final compatible = inputs
        .where(
          (i) => i.scope == requiredScope && i.periodType == requiredPeriodType,
        )
        .toList();
    final excluded = inputs.length - compatible.length;

    double? median(Iterable<double?> raw) {
      final values = raw.whereType<double>().where((v) => v.isFinite).toList()
        ..sort();
      if (values.isEmpty) return null;
      final mid = values.length ~/ 2;
      if (values.length.isOdd) return roundMetric(values[mid]);
      return roundMetric((values[mid - 1] + values[mid]) / 2.0);
    }

    final patValues = compatible.map((c) => c.pat).whereType<double>().toList();
    final posPatPct = patValues.isNotEmpty
        ? roundMetric(
            (patValues.where((v) => v > 0).length / patValues.length) * 100.0,
          )
        : null;

    return SectorFundamentalsAggregate(
      groupName: groupName,
      scope: requiredScope,
      periodType: requiredPeriodType,
      includedCompanies: compatible.length,
      missingObservations: excluded,
      medianRevenueGrowthPct: median(compatible.map((c) => c.revenueGrowthPct)),
      medianPatGrowthPct: median(compatible.map((c) => c.patGrowthPct)),
      medianEbitdaMarginPct: median(compatible.map((c) => c.ebitdaMarginPct)),
      medianRoePct: median(compatible.map((c) => c.roePct)),
      medianRocePct: median(compatible.map((c) => c.rocePct)),
      medianDebtToEquity: median(compatible.map((c) => c.debtToEquity)),
      medianPeRatio: median(compatible.map((c) => c.peRatio)),
      pctPositivePat: posPatPct,
    );
  }
}
