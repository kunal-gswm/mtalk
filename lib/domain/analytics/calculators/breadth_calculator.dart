import '../models/analytics_result.dart';
import '../models/market_breadth.dart';
import 'moving_average_calculator.dart';

/// Input series for a single constituent in a breadth universe.
class BreadthConstituentInput {
  const BreadthConstituentInput({
    required this.instrumentId,
    required this.sortedObservations,
    this.isExcluded = false,
  });

  final int instrumentId;
  final List<PriceObservation> sortedObservations;
  final bool isExcluded;
}

/// Computes market-wide or sector breadth with explicit coverage accounting.
class BreadthCalculator {
  const BreadthCalculator({
    this.maCalculator = const MovingAverageCalculator(),
  });

  final MovingAverageCalculator maCalculator;

  MarketBreadthSnapshot calculate({
    required String universe,
    required String asOfDate,
    required List<BreadthConstituentInput> constituents,
    String version = kAnalyticsVersion,
  }) {
    final total = constituents.length;
    var advancers = 0;
    var decliners = 0;
    var unchanged = 0;

    var missingPrice = 0;
    var insufficient1d = 0;
    var excluded = 0;

    var above20 = 0;
    var valid20 = 0;
    var insufficient20 = 0;

    var above50 = 0;
    var valid50 = 0;
    var insufficient50 = 0;

    var above200 = 0;
    var valid200 = 0;
    var insufficient200 = 0;

    var newHighs = 0;
    var newLows = 0;
    var valid52w = 0;
    var insufficient52w = 0;

    for (final c in constituents) {
      if (c.isExcluded) {
        excluded++;
        continue;
      }

      final obs = c.sortedObservations;
      if (obs.isEmpty || obs.last.tradeDate != asOfDate) {
        missingPrice++;
        continue;
      }

      final current = obs.last;

      // 1D Advance / Decline / Unchanged
      if (obs.length >= 2) {
        final prev = obs[obs.length - 2];
        if (current.close > prev.close) {
          advancers++;
        } else if (current.close < prev.close) {
          decliners++;
        } else {
          unchanged++;
        }
      } else {
        insufficient1d++;
      }

      // % above SMA 20
      final sma20 = maCalculator.calculateSma(
        identifier: '${c.instrumentId}',
        asOfDate: asOfDate,
        sortedObservations: obs,
        window: 20,
        version: version,
      );
      if (sma20.isValid) {
        valid20++;
        if (current.close > sma20.value!) above20++;
      } else {
        insufficient20++;
      }

      // % above SMA 50
      final sma50 = maCalculator.calculateSma(
        identifier: '${c.instrumentId}',
        asOfDate: asOfDate,
        sortedObservations: obs,
        window: 50,
        version: version,
      );
      if (sma50.isValid) {
        valid50++;
        if (current.close > sma50.value!) above50++;
      } else {
        insufficient50++;
      }

      // % above SMA 200
      final sma200 = maCalculator.calculateSma(
        identifier: '${c.instrumentId}',
        asOfDate: asOfDate,
        sortedObservations: obs,
        window: 200,
        version: version,
      );
      if (sma200.isValid) {
        valid200++;
        if (current.close > sma200.value!) above200++;
      } else {
        insufficient200++;
      }

      // New 52-week highs / lows (252 trading sessions)
      if (obs.length >= 252) {
        valid52w++;
        final start = obs.length - 252;
        var maxHigh = obs[start].high;
        var minLow = obs[start].low;
        for (var i = start + 1; i < obs.length; i++) {
          if (obs[i].high > maxHigh) maxHigh = obs[i].high;
          if (obs[i].low < minLow) minLow = obs[i].low;
        }
        if (current.high >= maxHigh) newHighs++;
        if (current.low <= minLow) newLows++;
      } else {
        insufficient52w++;
      }
    }

    final valid1d = advancers + decliners + unchanged;
    final advancePct = valid1d > 0
        ? roundMetric((advancers / valid1d) * 100.0)
        : null;
    final declinePct = valid1d > 0
        ? roundMetric((decliners / valid1d) * 100.0)
        : null;

    double? adRatio;
    String? adNote;
    if (valid1d == 0) {
      adNote = 'No valid advance/decline observations.';
    } else if (decliners == 0) {
      adRatio = null;
      adNote = 'Undefined (0 decliners; division by zero avoided).';
    } else {
      adRatio = roundMetric(advancers / decliners);
    }

    return MarketBreadthSnapshot(
      universe: universe,
      asOfDate: asOfDate,
      metricVersion: version,
      advancers: advancers,
      decliners: decliners,
      unchanged: unchanged,
      advancePct: advancePct,
      declinePct: declinePct,
      advanceDeclineRatio: adRatio,
      advanceDeclineNote: adNote,
      pctAboveSma20: valid20 > 0
          ? roundMetric((above20 / valid20) * 100.0)
          : null,
      pctAboveSma50: valid50 > 0
          ? roundMetric((above50 / valid50) * 100.0)
          : null,
      pctAboveSma200: valid200 > 0
          ? roundMetric((above200 / valid200) * 100.0)
          : null,
      new52wHighs: newHighs,
      new52wLows: newLows,
      coverage: DataCoverage(
        totalConstituents: total,
        validObservations: valid1d,
        missingPrices: missingPrice,
        insufficientHistory: insufficient1d,
        excludedInstruments: excluded,
      ),
      sma20Coverage: DataCoverage(
        totalConstituents: total,
        validObservations: valid20,
        missingPrices: missingPrice,
        insufficientHistory: insufficient20,
        excludedInstruments: excluded,
      ),
      sma50Coverage: DataCoverage(
        totalConstituents: total,
        validObservations: valid50,
        missingPrices: missingPrice,
        insufficientHistory: insufficient50,
        excludedInstruments: excluded,
      ),
      sma200Coverage: DataCoverage(
        totalConstituents: total,
        validObservations: valid200,
        missingPrices: missingPrice,
        insufficientHistory: insufficient200,
        excludedInstruments: excluded,
      ),
      highLowCoverage: DataCoverage(
        totalConstituents: total,
        validObservations: valid52w,
        missingPrices: missingPrice,
        insufficientHistory: insufficient52w,
        excludedInstruments: excluded,
      ),
      validity: valid1d > 0
          ? AnalyticsValidity.valid
          : AnalyticsValidity.missingData,
    );
  }
}
