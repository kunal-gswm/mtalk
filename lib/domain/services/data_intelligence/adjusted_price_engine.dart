import '../../analytics/models/analytics_result.dart';

enum PriceAdjustmentType {
  raw('RAW'),
  splitBonusAdjusted('SPLIT_BONUS_ADJUSTED'),
  totalReturnAdjusted('TOTAL_RETURN_ADJUSTED');

  const PriceAdjustmentType(this.label);
  final String label;
}

class CorporateActionFactor {
  const CorporateActionFactor({
    required this.actionId,
    required this.actionType, // SPLIT, BONUS, DIVIDEND
    required this.exDate, // ISO YYYY-MM-DD
    required this.factor, // Multiplicative factor applied to dates < exDate
  });

  final String actionId;
  final String actionType;
  final String exDate;
  final double factor;
}

/// Pure-Dart corporate-action adjustment engine.
/// Never overwrites raw [PriceObservation] instances; emits a separate series.
class AdjustedPriceEngine {
  const AdjustedPriceEngine();

  /// Computes split/bonus multiplicative adjustment factor.
  /// Example: 1:1 bonus (ratioNew=1, ratioHeld=1) -> factor = `1 / (1 + 1) = 0.5`.
  /// Example: 2:1 split (oldFaceValue=10, newFaceValue=5) -> factor = `5 / 10 = 0.5`.
  static double? splitFactor({
    required double oldFaceValue,
    required double newFaceValue,
  }) {
    if (oldFaceValue <= 0 ||
        newFaceValue <= 0 ||
        !oldFaceValue.isFinite ||
        !newFaceValue.isFinite) {
      return null;
    }
    return newFaceValue / oldFaceValue;
  }

  static double? bonusFactor({
    required double bonusShares,
    required double heldShares,
  }) {
    if (bonusShares < 0 ||
        heldShares <= 0 ||
        !bonusShares.isFinite ||
        !heldShares.isFinite) {
      return null;
    }
    return heldShares / (heldShares + bonusShares);
  }

  /// Cash-dividend total-return factor: `(prevClose - cashDividend) / prevClose`.
  /// Returns `null` if dividend is negative, prevClose <= 0, or dividend >= prevClose.
  static double? dividendFactor({
    required double cashDividendPerShare,
    required double prevClose,
  }) {
    if (cashDividendPerShare < 0 ||
        prevClose <= 0 ||
        !cashDividendPerShare.isFinite ||
        !prevClose.isFinite ||
        cashDividendPerShare >= prevClose) {
      return null;
    }
    return (prevClose - cashDividendPerShare) / prevClose;
  }

  /// Applies unique valid [actions] backward to dates strictly prior to `exDate`.
  /// Deduplicates by `actionId` so the same corporate action is never applied twice.
  List<PriceObservation> adjustSeries({
    required List<PriceObservation> rawObservations,
    required List<CorporateActionFactor> actions,
    bool includeDividends = false,
  }) {
    final seenIds = <String>{};
    final applicable = actions.where((a) {
      if (!seenIds.add(a.actionId)) return false;
      if (!a.factor.isFinite || a.factor <= 0) return false;
      if (a.actionType == 'DIVIDEND' && !includeDividends) return false;
      return true;
    }).toList();

    return rawObservations.map((obs) {
      var factor = 1.0;
      for (final a in applicable) {
        if (obs.tradeDate.compareTo(a.exDate) < 0) {
          factor *= a.factor;
        }
      }
      return PriceObservation(
        tradeDate: obs.tradeDate,
        open: obs.open != null ? roundMetric(obs.open! * factor) : null,
        high: roundMetric(obs.high * factor),
        low: roundMetric(obs.low * factor),
        close: roundMetric(obs.close * factor),
        volume: factor > 0 ? (obs.volume / factor).round() : obs.volume,
        deliverablePct: obs.deliverablePct,
      );
    }).toList();
  }
}
