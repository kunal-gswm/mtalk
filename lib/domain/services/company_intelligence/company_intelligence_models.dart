import '../../../data/adapters/models/financial_statement_model.dart';

enum CompanyDataQualityStatus {
  complete('COMPLETE'),
  partial('PARTIAL'),
  stale('STALE'),
  unavailable('UNAVAILABLE');

  const CompanyDataQualityStatus(this.label);
  final String label;
}

class CompanyProfileData {
  const CompanyProfileData({
    required this.instrumentId,
    required this.symbol,
    required this.name,
    required this.exchange,
    this.isin,
    this.sectorName,
    this.industryName,
    this.latestClose,
    this.prevClose,
    this.dailyChangePct,
    this.asOfDate,
    this.high52w,
    this.low52w,
    this.dma20,
    this.dma50,
    this.dma200,
  });

  final int instrumentId;
  final String symbol;
  final String name;
  final String exchange;
  final String? isin;
  final String? sectorName;
  final String? industryName;
  final double? latestClose;
  final double? prevClose;
  final double? dailyChangePct;
  final String? asOfDate;
  final double? high52w;
  final double? low52w;
  final double? dma20;
  final double? dma50;
  final double? dma200;
}

class ProfitabilitySnapshot {
  const ProfitabilitySnapshot({
    this.ebitdaMarginPct,
    this.operatingMarginPct,
    this.netProfitMarginPct,
    this.roePct,
    this.rocePct,
    this.roaPct,
    this.assetTurnover,
    this.interestCoverage,
    this.usesClosingBalanceApproximation = true,
  });

  final double? ebitdaMarginPct;
  final double? operatingMarginPct;
  final double? netProfitMarginPct;
  final double? roePct;
  final double? rocePct;
  final double? roaPct;
  final double? assetTurnover;
  final double? interestCoverage;
  final bool usesClosingBalanceApproximation;
}

class BalanceSheetSnapshot {
  const BalanceSheetSnapshot({
    this.totalAssets,
    this.totalEquity,
    this.totalLiabilities,
    this.borrowings,
    this.cashAndEquivalents,
    this.investments,
    this.inventories,
    this.tradeReceivables,
    this.tradePayables,
    this.debtToEquity,
    this.netDebt,
    this.cashToDebt,
    this.workingCapital,
    this.currentRatio,
    this.quickRatio,
  });

  final double? totalAssets;
  final double? totalEquity;
  final double? totalLiabilities;
  final double? borrowings;
  final double? cashAndEquivalents;
  final double? investments;
  final double? inventories;
  final double? tradeReceivables;
  final double? tradePayables;
  final double? debtToEquity;
  final double? netDebt;
  final double? cashToDebt;
  final double? workingCapital;
  final double? currentRatio;
  final double? quickRatio;
}

class CashFlowSnapshot {
  const CashFlowSnapshot({
    this.operatingCashFlow,
    this.investingCashFlow,
    this.financingCashFlow,
    this.capex,
    this.freeCashFlow,
    this.ocfToPatRatio,
    this.cashConversionPct,
    this.hasNegativeOcf = false,
  });

  final double? operatingCashFlow;
  final double? investingCashFlow;
  final double? financingCashFlow;
  final double? capex;
  final double? freeCashFlow;
  final double? ocfToPatRatio;
  final double? cashConversionPct;
  final bool hasNegativeOcf;
}

class FinancialPeriodSummary {
  const FinancialPeriodSummary({
    required this.periodId,
    required this.periodEnd,
    this.filingDate,
    required this.periodType,
    required this.scope,
    required this.currency,
    required this.unit,
    required this.isAudited,
    required this.source,
    required this.lineItems,
  });

  final int periodId;
  final String periodEnd;

  /// Verified public filing/announcement date (ISO YYYY-MM-DD), or `null`
  /// when unknown. Never silently substituted with [periodEnd].
  final String? filingDate;
  final String periodType;
  final FinancialScope scope;
  final String currency;
  final String unit;
  final bool isAudited;
  final String source;
  final Map<String, double> lineItems;
}

class ValuationSnapshot {
  const ValuationSnapshot({
    required this.calculationDate,
    this.priceDate,
    this.financialPeriodEnd,
    this.scope,
    this.marketCapCrore,
    this.peRatio,
    this.pbRatio,
    this.priceToSales,
    this.enterpriseValueCrore,
    this.evToEbitda,
    this.earningsYieldPct,
    this.dividendYieldPct,
    this.note,
  });

  final String calculationDate;
  final String? priceDate;
  final String? financialPeriodEnd;
  final FinancialScope? scope;
  final double? marketCapCrore;
  final double? peRatio;
  final double? pbRatio;
  final double? priceToSales;
  final double? enterpriseValueCrore;
  final double? evToEbitda;
  final double? earningsYieldPct;
  final double? dividendYieldPct;
  final String? note;
}

class PeerComparisonRow {
  const PeerComparisonRow({
    required this.symbol,
    required this.companyName,
    this.latestClose,
    this.revenueGrowthPct,
    this.patGrowthPct,
    this.netProfitMarginPct,
    this.roePct,
    this.debtToEquity,
    this.peRatio,
  });

  final String symbol;
  final String companyName;
  final double? latestClose;
  final double? revenueGrowthPct;
  final double? patGrowthPct;
  final double? netProfitMarginPct;
  final double? roePct;
  final double? debtToEquity;
  final double? peRatio;
}

class ResearchObservation {
  const ResearchObservation({
    required this.category, // STRENGTH, RISK, LIMITATION
    required this.text,
    required this.provenance,
  });

  final String category;
  final String text;
  final String provenance;
}

class CompanyResearchSummary {
  const CompanyResearchSummary({
    required this.strengths,
    required this.risks,
    required this.dataLimitations,
  });

  final List<ResearchObservation> strengths;
  final List<ResearchObservation> risks;
  final List<ResearchObservation> dataLimitations;
}

class CompanyDataQualityReport {
  const CompanyDataQualityReport({
    required this.status,
    required this.priceSessionCount,
    required this.financialPeriodCount,
    required this.eventCount,
    required this.newsCount,
    this.latestPriceDate,
    this.latestPeriodEnd,
  });

  final CompanyDataQualityStatus status;
  final int priceSessionCount;
  final int financialPeriodCount;
  final int eventCount;
  final int newsCount;
  final String? latestPriceDate;
  final String? latestPeriodEnd;
}
