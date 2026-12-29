import 'dart:convert';

enum ScreenerUniverseType {
  allEquities('ALL_EQUITIES', 'All Equities'),
  marketIndex('INDEX', 'Index'),
  sector('SECTOR', 'Sector'),
  industry('INDUSTRY', 'Industry'),
  watchlist('WATCHLIST', 'Watchlist'),
  custom('CUSTOM', 'Custom');

  const ScreenerUniverseType(this.code, this.label);
  final String code;
  final String label;

  static ScreenerUniverseType fromCode(String? code) {
    for (final v in values) {
      if (v.code == code) return v;
    }
    return ScreenerUniverseType.allEquities;
  }
}

enum ScreenerLogicOperator {
  and('AND'),
  or('OR');

  const ScreenerLogicOperator(this.code);
  final String code;

  static ScreenerLogicOperator fromCode(String? code) {
    return code == 'OR' ? ScreenerLogicOperator.or : ScreenerLogicOperator.and;
  }
}

enum ScreenerMetricCategory {
  valuation('Valuation'),
  quality('Financial Quality'),
  growth('Growth'),
  market('Market'),
  ownership('Ownership');

  const ScreenerMetricCategory(this.label);
  final String label;
}

enum ScreenerMetric {
  // Valuation
  pe('PE', 'P/E', ScreenerMetricCategory.valuation),
  pb('PB', 'P/B', ScreenerMetricCategory.valuation),
  ps('PS', 'P/S', ScreenerMetricCategory.valuation),
  evToEbitda('EV_EBITDA', 'EV/EBITDA', ScreenerMetricCategory.valuation),
  evToEbit('EV_EBIT', 'EV/EBIT', ScreenerMetricCategory.valuation),
  dividendYield(
    'DIV_YIELD',
    'Dividend Yield %',
    ScreenerMetricCategory.valuation,
  ),
  earningsYield(
    'EARN_YIELD',
    'Earnings Yield %',
    ScreenerMetricCategory.valuation,
  ),
  fcfYield('FCF_YIELD', 'FCF Yield %', ScreenerMetricCategory.valuation),
  marketCap('MARKET_CAP', 'Market Cap (Cr)', ScreenerMetricCategory.valuation),

  // Financial Quality
  roe('ROE', 'ROE %', ScreenerMetricCategory.quality),
  roce('ROCE', 'ROCE %', ScreenerMetricCategory.quality),
  operatingMargin(
    'OP_MARGIN',
    'Operating Margin %',
    ScreenerMetricCategory.quality,
  ),
  netProfitMargin('NET_MARGIN', 'Net Margin %', ScreenerMetricCategory.quality),
  debtToEquity('DE', 'Debt/Equity', ScreenerMetricCategory.quality),
  interestCoverage(
    'INT_COV',
    'Interest Coverage',
    ScreenerMetricCategory.quality,
  ),
  currentRatio('CURR_RATIO', 'Current Ratio', ScreenerMetricCategory.quality),
  operatingCashFlow(
    'OCF',
    'Operating Cash Flow',
    ScreenerMetricCategory.quality,
  ),
  freeCashFlow('FCF', 'Free Cash Flow', ScreenerMetricCategory.quality),
  ocfToPat('OCF_PAT', 'OCF/PAT', ScreenerMetricCategory.quality),
  assetTurnover('ASSET_TURN', 'Asset Turnover', ScreenerMetricCategory.quality),

  // Growth
  revenueGrowthYoy('REV_YOY', 'Revenue YoY %', ScreenerMetricCategory.growth),
  revenueGrowthQoq('REV_QOQ', 'Revenue QoQ %', ScreenerMetricCategory.growth),
  profitGrowthYoy('PAT_YOY', 'PAT YoY %', ScreenerMetricCategory.growth),
  profitGrowthQoq('PAT_QOQ', 'PAT QoQ %', ScreenerMetricCategory.growth),
  ebitdaGrowth('EBITDA_GR', 'EBITDA Growth %', ScreenerMetricCategory.growth),
  epsGrowth('EPS_GR', 'EPS Growth %', ScreenerMetricCategory.growth),
  revenueCagr3y(
    'REV_CAGR_3Y',
    'Revenue 3Y CAGR %',
    ScreenerMetricCategory.growth,
  ),
  revenueCagr5y(
    'REV_CAGR_5Y',
    'Revenue 5Y CAGR %',
    ScreenerMetricCategory.growth,
  ),

  // Market
  close('CLOSE', 'Close Price', ScreenerMetricCategory.market),
  return1d('RET_1D', '1D Return %', ScreenerMetricCategory.market),
  return1m('RET_1M', '1M Return %', ScreenerMetricCategory.market),
  return3m('RET_3M', '3M Return %', ScreenerMetricCategory.market),
  return6m('RET_6M', '6M Return %', ScreenerMetricCategory.market),
  return1y('RET_1Y', '1Y Return %', ScreenerMetricCategory.market),
  rsNifty50('RS_NIFTY', 'RS vs Nifty 50', ScreenerMetricCategory.market),
  rsSector('RS_SECTOR', 'RS vs Sector', ScreenerMetricCategory.market),
  priceVsSma20('VS_SMA20', 'Price vs SMA20 %', ScreenerMetricCategory.market),
  priceVsSma50('VS_SMA50', 'Price vs SMA50 %', ScreenerMetricCategory.market),
  priceVsSma200(
    'VS_SMA200',
    'Price vs SMA200 %',
    ScreenerMetricCategory.market,
  ),
  volume('VOLUME', 'Volume', ScreenerMetricCategory.market),
  volumeRatio('VOL_RATIO', 'Volume Ratio', ScreenerMetricCategory.market),

  // Ownership
  promoterHolding(
    'PROMOTER_PCT',
    'Promoter Holding %',
    ScreenerMetricCategory.ownership,
  ),
  fiiHolding('FII_PCT', 'FII/FPI Holding %', ScreenerMetricCategory.ownership),
  diiHolding('DII_PCT', 'DII Holding %', ScreenerMetricCategory.ownership),
  publicHolding(
    'PUBLIC_PCT',
    'Public Holding %',
    ScreenerMetricCategory.ownership,
  ),
  promoterPledge(
    'PLEDGE_PCT',
    'Promoter Pledge %',
    ScreenerMetricCategory.ownership,
  ),
  promoterChangeQoq(
    'PROMOTER_CHG',
    'Promoter QoQ Chg (pp)',
    ScreenerMetricCategory.ownership,
  );

  const ScreenerMetric(this.code, this.label, this.category);
  final String code;
  final String label;
  final ScreenerMetricCategory category;

  static ScreenerMetric? fromCode(String? code) {
    if (code == null) return null;
    for (final m in values) {
      if (m.code == code) return m;
    }
    return null;
  }
}

class ScreenerCondition {
  const ScreenerCondition({
    required this.metric,
    this.min,
    this.max,
    this.includeMissing = false,
  });

  final ScreenerMetric metric;
  final double? min;
  final double? max;

  /// When false (default), companies with null/missing data for [metric] do NOT
  /// match this condition. Missing disclosures are never treated as zero.
  final bool includeMissing;

  bool get isValid =>
      (min != null || max != null) &&
      (min == null || max == null || min! <= max!);

  bool evaluate(double? value) {
    if (value == null || value.isNaN || value.isInfinite) {
      return includeMissing;
    }
    if (min != null && value < min!) return false;
    if (max != null && value > max!) return false;
    return true;
  }

  Map<String, dynamic> toJson() => {
    'metric': metric.code,
    if (min != null) 'min': min,
    if (max != null) 'max': max,
    'includeMissing': includeMissing,
  };

  factory ScreenerCondition.fromJson(Map<String, dynamic> json) {
    final metric =
        ScreenerMetric.fromCode(json['metric'] as String?) ??
        ScreenerMetric.return1d;
    return ScreenerCondition(
      metric: metric,
      min: (json['min'] as num?)?.toDouble(),
      max: (json['max'] as num?)?.toDouble(),
      includeMissing: (json['includeMissing'] as bool?) ?? false,
    );
  }
}

class AdvancedScreenerQuery {
  const AdvancedScreenerQuery({
    this.searchQuery = '',
    this.universeType = ScreenerUniverseType.allEquities,
    this.universeRef,
    this.customSymbols = const [],
    this.conditions = const [],
    this.logicOperator = ScreenerLogicOperator.and,
    this.sortMetric = ScreenerMetric.return1d,
    this.sortDescending = true,
    this.page = 0,
    this.pageSize = 50,
  });

  final String searchQuery;
  final ScreenerUniverseType universeType;
  final String? universeRef;
  final List<String> customSymbols;
  final List<ScreenerCondition> conditions;
  final ScreenerLogicOperator logicOperator;
  final ScreenerMetric sortMetric;
  final bool sortDescending;
  final int page;
  final int pageSize;

  String encodeConditionsJson() =>
      jsonEncode(conditions.map((c) => c.toJson()).toList());

  static List<ScreenerCondition> decodeConditionsJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(ScreenerCondition.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  String? validate() {
    for (final c in conditions) {
      if (c.min != null && c.max != null && c.min! > c.max!) {
        return '${c.metric.label}: min (${c.min}) cannot exceed max (${c.max})';
      }
    }
    if (page < 0) return 'Page cannot be negative';
    if (pageSize <= 0) return 'Page size must be positive';
    return null;
  }
}

class ScreenerCandidateSnapshot {
  const ScreenerCandidateSnapshot({
    required this.instrumentId,
    required this.symbol,
    required this.companyName,
    this.sectorId,
    this.sectorName,
    this.industryId,
    this.industryName,
    this.asOfDate,
    this.deliveryPct,
    this.metrics = const {},
  });

  final int instrumentId;
  final String symbol;
  final String companyName;
  final int? sectorId;
  final String? sectorName;
  final int? industryId;
  final String? industryName;
  final String? asOfDate;
  final double? deliveryPct;
  final Map<ScreenerMetric, double?> metrics;

  double? valueOf(ScreenerMetric metric) => metrics[metric];
}

class ScreenerPageResult {
  const ScreenerPageResult({
    required this.items,
    required this.totalMatches,
    required this.totalEvaluated,
    required this.page,
    required this.pageSize,
    this.validationError,
  });

  final List<ScreenerCandidateSnapshot> items;
  final int totalMatches;
  final int totalEvaluated;
  final int page;
  final int pageSize;
  final String? validationError;

  bool get hasMore => (page + 1) * pageSize < totalMatches;
}
