import '../../../data/adapters/nse/nse_shareholding_adapter.dart';

class DataQualityAnomaly {
  const DataQualityAnomaly({
    required this.code,
    required this.symbol,
    required this.message,
  });

  final String code;
  final String symbol;
  final String message;
}

/// Non-destructive anomaly detector emitting warnings without mutating raw data.
abstract final class Phase7AnomalyDetector {
  static List<DataQualityAnomaly> checkShareholding(
    ShareholdingSnapshot snapshot,
  ) {
    final warnings = <DataQualityAnomaly>[];
    if (!snapshot.isTotalReconciled()) {
      warnings.add(
        DataQualityAnomaly(
          code: 'OWNERSHIP_TOTAL_MISMATCH',
          symbol: snapshot.symbol,
          message:
              'Reported ownership sums to ${snapshot.totalReportedPct.toStringAsFixed(2)}% (expected ~100%).',
        ),
      );
    }
    return warnings;
  }

  static DataQualityAnomaly? checkShareCountJump({
    required String symbol,
    required double previousSharesCrore,
    required double currentSharesCrore,
    double maxUnexplainedJumpPct = 25.0,
  }) {
    if (previousSharesCrore <= 0 || currentSharesCrore <= 0) {
      return DataQualityAnomaly(
        code: 'INVALID_SHARE_COUNT',
        symbol: symbol,
        message: 'Non-positive share count encountered.',
      );
    }
    final pct = (((currentSharesCrore / previousSharesCrore) - 1.0) * 100.0)
        .abs();
    if (pct > maxUnexplainedJumpPct) {
      return DataQualityAnomaly(
        code: 'UNEXPLAINED_SHARE_COUNT_JUMP',
        symbol: symbol,
        message:
            'Share count changed by ${pct.toStringAsFixed(1)}% (> ${maxUnexplainedJumpPct.toStringAsFixed(1)}% threshold).',
      );
    }
    return null;
  }
}
