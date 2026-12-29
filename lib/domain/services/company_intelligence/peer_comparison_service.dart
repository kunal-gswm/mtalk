import '../../../data/adapters/models/financial_statement_model.dart';

class PeerCompanyInput {
  const PeerCompanyInput({
    required this.symbol,
    required this.companyName,
    this.sectorName,
    this.industryName,
    this.scope,
    this.periodType,
    this.periodEnd,
    this.currency,
    this.unit,
    this.metrics = const {},
  });

  final String symbol;
  final String companyName;
  final String? sectorName;
  final String? industryName;
  final FinancialScope? scope;
  final String? periodType;
  final String? periodEnd;
  final String? currency;
  final String? unit;

  /// Named metric keys mapped to nullable values (missing != zero).
  final Map<String, double?> metrics;
}

class PeerMetricComparison {
  const PeerMetricComparison({
    required this.metricKey,
    required this.label,
    required this.higherIsBetter,
    required this.valuesBySymbol,
    this.leaderSymbol,
    this.medianValue,
  });

  final String metricKey;
  final String label;
  final bool higherIsBetter;
  final Map<String, double?> valuesBySymbol;
  final String? leaderSymbol;
  final double? medianValue;
}

class PeerComparisonResult {
  const PeerComparisonResult({
    required this.companies,
    required this.comparisons,
    required this.compatibilityWarnings,
    this.isValid = true,
    this.validationError,
  });

  final List<PeerCompanyInput> companies;
  final List<PeerMetricComparison> comparisons;
  final List<String> compatibilityWarnings;
  final bool isValid;
  final String? validationError;
}

/// Pure-Dart multi-company peer comparison engine (2-6 companies).
/// Enforces explicit compatibility warnings for scope, periodType, currency, and unit.
class PeerComparisonService {
  const PeerComparisonService();

  static const int minCompanies = 2;
  static const int maxCompanies = 6;

  static const List<(String key, String label, bool higherIsBetter)>
  defaultMetricSpecs = [
    ('revenue', 'Revenue', true),
    ('revenueGrowthPct', 'Revenue Growth %', true),
    ('ebitdaMarginPct', 'EBITDA Margin %', true),
    ('operatingMarginPct', 'Operating Margin %', true),
    ('netProfitMarginPct', 'Net Profit Margin %', true),
    ('pat', 'Net Profit (PAT)', true),
    ('patGrowthPct', 'PAT Growth %', true),
    ('eps', 'EPS', true),
    ('ocf', 'Operating Cash Flow', true),
    ('fcf', 'Free Cash Flow', true),
    ('roePct', 'ROE %', true),
    ('rocePct', 'ROCE %', true),
    ('debtToEquity', 'Debt / Equity', false),
    ('interestCoverage', 'Interest Coverage', true),
    ('marketCapCrore', 'Market Cap (Cr)', true),
    ('peRatio', 'P/E', false),
    ('pbRatio', 'P/B', false),
    ('evToEbitda', 'EV / EBITDA', false),
  ];

  PeerComparisonResult compare(
    List<PeerCompanyInput> companies, {
    List<(String key, String label, bool higherIsBetter)> metricSpecs =
        defaultMetricSpecs,
  }) {
    if (companies.length < minCompanies) {
      return PeerComparisonResult(
        companies: companies,
        comparisons: const [],
        compatibilityWarnings: const [],
        isValid: false,
        validationError: 'Select at least $minCompanies companies to compare.',
      );
    }
    if (companies.length > maxCompanies) {
      return PeerComparisonResult(
        companies: companies.take(maxCompanies).toList(),
        comparisons: const [],
        compatibilityWarnings: const [],
        isValid: false,
        validationError: 'Compare at most $maxCompanies companies at a time.',
      );
    }

    final uniqueSymbols = companies.map((c) => c.symbol.toUpperCase()).toSet();
    if (uniqueSymbols.length != companies.length) {
      return PeerComparisonResult(
        companies: companies,
        comparisons: const [],
        compatibilityWarnings: const [],
        isValid: false,
        validationError:
            'Duplicate companies selected. Choose distinct symbols.',
      );
    }

    final warnings = <String>[];
    final scopes = companies
        .map((c) => c.scope)
        .whereType<FinancialScope>()
        .toSet();
    if (scopes.length > 1) {
      warnings.add(
        'Mixed financial scopes detected (${scopes.map((s) => s.name).join(', ')}). Compare standalone with standalone or consolidated with consolidated.',
      );
    }
    final periodTypes = companies
        .map((c) => c.periodType)
        .whereType<String>()
        .toSet();
    if (periodTypes.length > 1) {
      warnings.add(
        'Mixed reporting period types detected (${periodTypes.join(', ')}).',
      );
    }
    final units = companies.map((c) => c.unit).whereType<String>().toSet();
    if (units.length > 1) {
      warnings.add(
        'Mixed reporting units detected (${units.join(', ')}). Absolute values are not directly comparable.',
      );
    }
    final currencies = companies
        .map((c) => c.currency)
        .whereType<String>()
        .toSet();
    if (currencies.length > 1) {
      warnings.add('Mixed currencies detected (${currencies.join(', ')}).');
    }

    final comparisons = <PeerMetricComparison>[];
    for (final spec in metricSpecs) {
      final (key, label, higherIsBetter) = spec;
      final map = <String, double?>{
        for (final c in companies) c.symbol: c.metrics[key],
      };
      final nonNullEntries = map.entries
          .where(
            (e) => e.value != null && !e.value!.isNaN && !e.value!.isInfinite,
          )
          .toList();

      String? leader;
      double? median;
      if (nonNullEntries.isNotEmpty) {
        final sortedEntries = [...nonNullEntries]
          ..sort((a, b) => a.value!.compareTo(b.value!));
        leader = higherIsBetter
            ? sortedEntries.last.key
            : sortedEntries.first.key;
        final mid = sortedEntries.length ~/ 2;
        median = sortedEntries.length.isOdd
            ? sortedEntries[mid].value
            : (sortedEntries[mid - 1].value! + sortedEntries[mid].value!) / 2.0;
      }

      comparisons.add(
        PeerMetricComparison(
          metricKey: key,
          label: label,
          higherIsBetter: higherIsBetter,
          valuesBySymbol: map,
          leaderSymbol: leader,
          medianValue: median,
        ),
      );
    }

    return PeerComparisonResult(
      companies: companies,
      comparisons: comparisons,
      compatibilityWarnings: warnings,
    );
  }
}
