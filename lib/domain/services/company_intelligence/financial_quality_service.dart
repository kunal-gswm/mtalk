import 'company_intelligence_models.dart';

enum QualityPillarStatus {
  strong('STRONG'),
  adequate('ADEQUATE'),
  weak('WEAK'),
  insufficientData('INSUFFICIENT_DATA');

  const QualityPillarStatus(this.label);
  final String label;
}

class FinancialQualityPillar {
  const FinancialQualityPillar({
    required this.pillarName,
    required this.status,
    required this.evidence,
    required this.missingMetrics,
  });

  final String pillarName;
  final QualityPillarStatus status;
  final List<String> evidence;
  final List<String> missingMetrics;
}

class FinancialQualityReport {
  const FinancialQualityReport({
    required this.pillars,
    required this.overallObservations,
    required this.dataCoveragePct,
  });

  final List<FinancialQualityPillar> pillars;
  final List<String> overallObservations;
  final double dataCoveragePct;
}

/// Deterministic, traceable multi-pillar financial quality analyzer.
/// Does not output investment recommendations or arbitrary black-box scores.
class FinancialQualityService {
  const FinancialQualityService();

  FinancialQualityReport evaluate({
    ProfitabilitySnapshot? profitability,
    BalanceSheetSnapshot? balanceSheet,
    CashFlowSnapshot? cashFlow,
    double? revenueGrowthPct,
    double? patGrowthPct,
  }) {
    final pillars = <FinancialQualityPillar>[
      _evaluateProfitability(profitability),
      _evaluateGrowth(revenueGrowthPct, patGrowthPct),
      _evaluateBalanceSheet(balanceSheet),
      _evaluateCashFlow(cashFlow),
      _evaluateCapitalEfficiency(profitability),
    ];

    final totalMetrics = 10;
    var presentMetrics = 0;
    if (profitability?.operatingMarginPct != null) presentMetrics++;
    if (profitability?.netProfitMarginPct != null) presentMetrics++;
    if (profitability?.roePct != null) presentMetrics++;
    if (profitability?.rocePct != null) presentMetrics++;
    if (revenueGrowthPct != null) presentMetrics++;
    if (patGrowthPct != null) presentMetrics++;
    if (balanceSheet?.debtToEquity != null) presentMetrics++;
    if (balanceSheet?.netDebt != null) presentMetrics++;
    if (cashFlow?.operatingCashFlow != null) presentMetrics++;
    if (cashFlow?.ocfToPatRatio != null) presentMetrics++;

    final obs = <String>[];
    for (final p in pillars) {
      if (p.status == QualityPillarStatus.strong) {
        obs.add('${p.pillarName}: positive supporting evidence observed.');
      } else if (p.status == QualityPillarStatus.weak) {
        obs.add('${p.pillarName}: risk indicators observed in latest filing.');
      } else if (p.status == QualityPillarStatus.insufficientData) {
        obs.add('${p.pillarName}: insufficient disclosed metrics.');
      }
    }

    return FinancialQualityReport(
      pillars: pillars,
      overallObservations: obs,
      dataCoveragePct: (presentMetrics / totalMetrics * 100.0).roundToDouble(),
    );
  }

  FinancialQualityPillar _evaluateProfitability(ProfitabilitySnapshot? p) {
    final evidence = <String>[];
    final missing = <String>[];
    if (p?.operatingMarginPct != null) {
      evidence.add(
        'Operating margin: ${p!.operatingMarginPct!.toStringAsFixed(1)}%',
      );
    } else {
      missing.add('Operating margin');
    }
    if (p?.netProfitMarginPct != null) {
      evidence.add(
        'Net profit margin: ${p!.netProfitMarginPct!.toStringAsFixed(1)}%',
      );
    } else {
      missing.add('Net profit margin');
    }
    if (evidence.isEmpty) {
      return FinancialQualityPillar(
        pillarName: 'Profitability',
        status: QualityPillarStatus.insufficientData,
        evidence: evidence,
        missingMetrics: missing,
      );
    }
    final opm = p?.operatingMarginPct;
    final npm = p?.netProfitMarginPct;
    final status = ((opm != null && opm >= 15) && (npm != null && npm >= 10))
        ? QualityPillarStatus.strong
        : ((opm != null && opm < 0) || (npm != null && npm < 0))
        ? QualityPillarStatus.weak
        : QualityPillarStatus.adequate;
    return FinancialQualityPillar(
      pillarName: 'Profitability',
      status: status,
      evidence: evidence,
      missingMetrics: missing,
    );
  }

  FinancialQualityPillar _evaluateGrowth(double? revGrowth, double? patGrowth) {
    final evidence = <String>[];
    final missing = <String>[];
    if (revGrowth != null) {
      evidence.add('Revenue growth: ${revGrowth.toStringAsFixed(1)}%');
    } else {
      missing.add('Revenue growth');
    }
    if (patGrowth != null) {
      evidence.add('PAT growth: ${patGrowth.toStringAsFixed(1)}%');
    } else {
      missing.add('PAT growth');
    }
    if (evidence.isEmpty) {
      return FinancialQualityPillar(
        pillarName: 'Growth',
        status: QualityPillarStatus.insufficientData,
        evidence: evidence,
        missingMetrics: missing,
      );
    }
    final status =
        (revGrowth != null &&
            revGrowth >= 10 &&
            patGrowth != null &&
            patGrowth >= 10)
        ? QualityPillarStatus.strong
        : (revGrowth != null &&
              revGrowth < 0 &&
              patGrowth != null &&
              patGrowth < 0)
        ? QualityPillarStatus.weak
        : QualityPillarStatus.adequate;
    return FinancialQualityPillar(
      pillarName: 'Growth',
      status: status,
      evidence: evidence,
      missingMetrics: missing,
    );
  }

  FinancialQualityPillar _evaluateBalanceSheet(BalanceSheetSnapshot? b) {
    final evidence = <String>[];
    final missing = <String>[];
    if (b?.debtToEquity != null) {
      evidence.add('Debt/Equity: ${b!.debtToEquity!.toStringAsFixed(2)}x');
    } else {
      missing.add('Debt/Equity');
    }
    if (b?.netDebt != null) {
      evidence.add('Net debt: ${b!.netDebt!.toStringAsFixed(1)}');
    } else {
      missing.add('Net debt');
    }
    if (evidence.isEmpty) {
      return FinancialQualityPillar(
        pillarName: 'Balance Sheet',
        status: QualityPillarStatus.insufficientData,
        evidence: evidence,
        missingMetrics: missing,
      );
    }
    final de = b?.debtToEquity;
    final status = (de != null && de <= 0.5)
        ? QualityPillarStatus.strong
        : (de != null && de > 1.5)
        ? QualityPillarStatus.weak
        : QualityPillarStatus.adequate;
    return FinancialQualityPillar(
      pillarName: 'Balance Sheet',
      status: status,
      evidence: evidence,
      missingMetrics: missing,
    );
  }

  FinancialQualityPillar _evaluateCashFlow(CashFlowSnapshot? c) {
    final evidence = <String>[];
    final missing = <String>[];
    if (c?.operatingCashFlow != null) {
      evidence.add(
        'Operating cash flow: ${c!.operatingCashFlow!.toStringAsFixed(1)}',
      );
    } else {
      missing.add('Operating cash flow');
    }
    if (c?.ocfToPatRatio != null) {
      evidence.add('OCF/PAT: ${c!.ocfToPatRatio!.toStringAsFixed(2)}x');
    } else {
      missing.add('OCF/PAT');
    }
    if (evidence.isEmpty) {
      return FinancialQualityPillar(
        pillarName: 'Cash Flow',
        status: QualityPillarStatus.insufficientData,
        evidence: evidence,
        missingMetrics: missing,
      );
    }
    final ocf = c?.operatingCashFlow;
    final ocfPat = c?.ocfToPatRatio;
    final status = (ocf != null && ocf > 0 && ocfPat != null && ocfPat >= 0.8)
        ? QualityPillarStatus.strong
        : (ocf != null && ocf < 0)
        ? QualityPillarStatus.weak
        : QualityPillarStatus.adequate;
    return FinancialQualityPillar(
      pillarName: 'Cash Flow',
      status: status,
      evidence: evidence,
      missingMetrics: missing,
    );
  }

  FinancialQualityPillar _evaluateCapitalEfficiency(ProfitabilitySnapshot? p) {
    final evidence = <String>[];
    final missing = <String>[];
    if (p?.roePct != null) {
      evidence.add('ROE: ${p!.roePct!.toStringAsFixed(1)}%');
    } else {
      missing.add('ROE');
    }
    if (p?.rocePct != null) {
      evidence.add('ROCE: ${p!.rocePct!.toStringAsFixed(1)}%');
    } else {
      missing.add('ROCE');
    }
    if (evidence.isEmpty) {
      return FinancialQualityPillar(
        pillarName: 'Capital Efficiency',
        status: QualityPillarStatus.insufficientData,
        evidence: evidence,
        missingMetrics: missing,
      );
    }
    final roe = p?.roePct;
    final roce = p?.rocePct;
    final status = ((roce != null && roce >= 15) || (roe != null && roe >= 15))
        ? QualityPillarStatus.strong
        : ((roe != null && roe < 5) && (roce != null && roce < 5))
        ? QualityPillarStatus.weak
        : QualityPillarStatus.adequate;
    return FinancialQualityPillar(
      pillarName: 'Capital Efficiency',
      status: status,
      evidence: evidence,
      missingMetrics: missing,
    );
  }
}
