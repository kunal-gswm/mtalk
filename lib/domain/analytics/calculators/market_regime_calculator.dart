import '../models/analytics_result.dart';
import '../models/market_breadth.dart';

/// Transparent rule-based descriptive market regime classifier.
///
/// Exact rules (`v2.0`):
/// - Requires valid `pctAboveSma50`. Otherwise returns [MarketRegimeState.insufficientData].
/// - Let `indexBullish` = both Nifty 50 and Nifty 500 above SMA 50 (when available).
/// - Let `indexBearish` = both Nifty 50 and Nifty 500 below SMA 50 (when available).
/// - **Broad bullish participation:** `indexBullish` (or unavailable) AND `pctAboveSma50 >= 60` AND `(pctAboveSma200 == null || pctAboveSma200 >= 55)` AND `(sectorPositivePct == null || sectorPositivePct >= 60)` AND `(netNewHighs == null || netNewHighs >= 0)`.
/// - **Narrow bullish participation:** `nifty50AboveSma50 == true` AND `pctAboveSma50 < 50`.
/// - **Broad bearish participation:** `indexBearish` (or unavailable) AND `pctAboveSma50 <= 35` AND `(pctAboveSma200 == null || pctAboveSma200 <= 45)` AND `(sectorPositivePct == null || sectorPositivePct <= 40)` AND `(netNewHighs == null || netNewHighs <= 0)`.
/// - **Narrow bearish participation:** `nifty50AboveSma50 == false` AND `pctAboveSma50 >= 50`.
/// - **Mixed market:** all other valid states.
class MarketRegimeCalculator {
  const MarketRegimeCalculator();

  MarketRegimeSnapshot classify({
    required String asOfDate,
    required bool? nifty50AboveSma50,
    required bool? nifty500AboveSma50,
    required double? pctAboveSma50,
    required double? pctAboveSma200,
    required double? sectorPositivePct,
    required int? netNewHighs,
    String version = kAnalyticsVersion,
  }) {
    if (pctAboveSma50 == null) {
      return MarketRegimeSnapshot(
        asOfDate: asOfDate,
        metricVersion: version,
        state: MarketRegimeState.insufficientData,
        rationale: 'Missing % of stocks above SMA 50.',
        nifty50AboveSma50: nifty50AboveSma50,
        nifty500AboveSma50: nifty500AboveSma50,
        pctAboveSma50: null,
        pctAboveSma200: pctAboveSma200,
        sectorPositivePct: sectorPositivePct,
        netNewHighs: netNewHighs,
        validity: AnalyticsValidity.insufficientHistory,
      );
    }

    final indexBullish =
        (nifty50AboveSma50 ?? true) && (nifty500AboveSma50 ?? true);
    final indexBearish =
        (nifty50AboveSma50 == false) && (nifty500AboveSma50 == false);

    final broadBullish =
        indexBullish &&
        pctAboveSma50 >= 60.0 &&
        (pctAboveSma200 == null || pctAboveSma200 >= 55.0) &&
        (sectorPositivePct == null || sectorPositivePct >= 60.0) &&
        (netNewHighs == null || netNewHighs >= 0);

    final broadBearish =
        (indexBearish ||
            (nifty50AboveSma50 == null && nifty500AboveSma50 == null)) &&
        pctAboveSma50 <= 35.0 &&
        (pctAboveSma200 == null || pctAboveSma200 <= 45.0) &&
        (sectorPositivePct == null || sectorPositivePct <= 40.0) &&
        (netNewHighs == null || netNewHighs <= 0);

    final narrowBullish = nifty50AboveSma50 == true && pctAboveSma50 < 50.0;
    final narrowBearish = nifty50AboveSma50 == false && pctAboveSma50 >= 50.0;

    final (MarketRegimeState state, String rationale) = broadBullish
        ? (
            MarketRegimeState.broadBullish,
            'Index trend constructive with broad participation (>=60% above SMA50).',
          )
        : broadBearish
        ? (
            MarketRegimeState.broadBearish,
            'Index trend weak with broad selling (<=35% above SMA50).',
          )
        : narrowBullish
        ? (
            MarketRegimeState.narrowBullish,
            'Nifty 50 above SMA50 while <50% of universe participates.',
          )
        : narrowBearish
        ? (
            MarketRegimeState.narrowBearish,
            'Nifty 50 below SMA50 while >=50% of universe remains above SMA50.',
          )
        : (
            MarketRegimeState.mixed,
            'Conflicting index trend, breadth, or sector participation signals.',
          );

    return MarketRegimeSnapshot(
      asOfDate: asOfDate,
      metricVersion: version,
      state: state,
      rationale: rationale,
      nifty50AboveSma50: nifty50AboveSma50,
      nifty500AboveSma50: nifty500AboveSma50,
      pctAboveSma50: pctAboveSma50,
      pctAboveSma200: pctAboveSma200,
      sectorPositivePct: sectorPositivePct,
      netNewHighs: netNewHighs,
      validity: AnalyticsValidity.valid,
    );
  }
}
