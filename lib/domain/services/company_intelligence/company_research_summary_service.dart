import 'company_intelligence_models.dart';

/// Deterministic, non-LLM research summary generator.
/// Every observation is strictly traceable to a computed metric and period.
class CompanyResearchSummaryService {
  const CompanyResearchSummaryService();

  CompanyResearchSummary build({
    required CompanyProfileData profile,
    required FinancialPeriodSummary? latestPeriod,
    required double? revenueGrowthPct,
    required double? patGrowthPct,
    required ProfitabilitySnapshot? profitability,
    required BalanceSheetSnapshot? balanceSheet,
    required CashFlowSnapshot? cashFlow,
  }) {
    final strengths = <ResearchObservation>[];
    final risks = <ResearchObservation>[];
    final limitations = <ResearchObservation>[];

    final periodTag = latestPeriod != null
        ? '${latestPeriod.scope.dbValue} ${latestPeriod.periodType} (${latestPeriod.periodEnd})'
        : 'N/A';

    if (profile.latestClose == null) {
      limitations.add(
        const ResearchObservation(
          category: 'LIMITATION',
          text: 'No EOD market price history available for this company.',
          provenance: 'daily_prices',
        ),
      );
    }

    if (latestPeriod == null) {
      limitations.add(
        const ResearchObservation(
          category: 'LIMITATION',
          text: 'No normalized XBRL financial statements imported yet.',
          provenance: 'financial_periods',
        ),
      );
      return CompanyResearchSummary(
        strengths: strengths,
        risks: risks,
        dataLimitations: limitations,
      );
    }

    if (revenueGrowthPct != null) {
      if (revenueGrowthPct > 0) {
        strengths.add(
          ResearchObservation(
            category: 'STRENGTH',
            text:
                'Revenue increased by ${revenueGrowthPct.toStringAsFixed(2)}% over the comparable period.',
            provenance: periodTag,
          ),
        );
      } else if (revenueGrowthPct < 0) {
        risks.add(
          ResearchObservation(
            category: 'RISK',
            text:
                'Revenue declined by ${revenueGrowthPct.toStringAsFixed(2)}% over the comparable period.',
            provenance: periodTag,
          ),
        );
      }
    } else {
      limitations.add(
        ResearchObservation(
          category: 'LIMITATION',
          text: 'Comparable prior period unavailable for revenue growth.',
          provenance: periodTag,
        ),
      );
    }

    if (patGrowthPct != null) {
      if (patGrowthPct > 0) {
        strengths.add(
          ResearchObservation(
            category: 'STRENGTH',
            text:
                'Profit after tax grew by ${patGrowthPct.toStringAsFixed(2)}% over the comparable period.',
            provenance: periodTag,
          ),
        );
      } else if (patGrowthPct < 0) {
        risks.add(
          ResearchObservation(
            category: 'RISK',
            text:
                'PAT declined by ${patGrowthPct.toStringAsFixed(2)}%${(revenueGrowthPct ?? 0) > 0 ? ' despite revenue growth' : ''}.',
            provenance: periodTag,
          ),
        );
      }
    }

    if (profitability?.netProfitMarginPct != null) {
      final npm = profitability!.netProfitMarginPct!;
      if (npm < 0) {
        risks.add(
          ResearchObservation(
            category: 'RISK',
            text: 'Negative net profit margin (${npm.toStringAsFixed(2)}%).',
            provenance: periodTag,
          ),
        );
      } else if (npm >= 10) {
        strengths.add(
          ResearchObservation(
            category: 'STRENGTH',
            text: 'Net profit margin at ${npm.toStringAsFixed(2)}%.',
            provenance: periodTag,
          ),
        );
      }
    }

    if (balanceSheet?.debtToEquity != null &&
        balanceSheet!.debtToEquity! > 1.0) {
      risks.add(
        ResearchObservation(
          category: 'RISK',
          text:
              'Elevated debt-to-equity ratio of ${balanceSheet.debtToEquity!.toStringAsFixed(2)}x.',
          provenance: periodTag,
        ),
      );
    }

    if (cashFlow != null) {
      if (cashFlow.operatingCashFlow == null) {
        limitations.add(
          ResearchObservation(
            category: 'LIMITATION',
            text: 'Cash flow statement data unavailable for this period.',
            provenance: periodTag,
          ),
        );
      } else if (cashFlow.hasNegativeOcf) {
        risks.add(
          ResearchObservation(
            category: 'RISK',
            text:
                'Operating cash flow was negative (${cashFlow.operatingCashFlow!.toStringAsFixed(2)} Cr).',
            provenance: periodTag,
          ),
        );
      } else if (cashFlow.ocfToPatRatio != null &&
          cashFlow.ocfToPatRatio! < 0.7) {
        risks.add(
          ResearchObservation(
            category: 'RISK',
            text:
                'Operating cash flow remained below reported PAT (OCF/PAT = ${cashFlow.ocfToPatRatio!.toStringAsFixed(2)}x).',
            provenance: periodTag,
          ),
        );
      }
    }

    return CompanyResearchSummary(
      strengths: strengths,
      risks: risks,
      dataLimitations: limitations,
    );
  }
}
