import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/domain/analytics/calculators/breadth_calculator.dart';
import 'package:money_talks/domain/analytics/calculators/market_regime_calculator.dart';
import 'package:money_talks/domain/analytics/calculators/moving_average_calculator.dart';
import 'package:money_talks/domain/analytics/calculators/relative_strength_calculator.dart';
import 'package:money_talks/domain/analytics/calculators/returns_calculator.dart';
import 'package:money_talks/domain/analytics/calculators/sector_rotation_calculator.dart';
import 'package:money_talks/domain/analytics/calculators/volume_calculator.dart';
import 'package:money_talks/domain/analytics/models/analytics_result.dart';
import 'package:money_talks/domain/analytics/models/market_breadth.dart';
import 'package:money_talks/domain/analytics/models/sector_rotation.dart';
import 'package:money_talks/domain/analytics/validators/analytics_data_validator.dart';

List<PriceObservation> _seriesFromCloses(
  List<double> closes, {
  List<int>? volumes,
  List<double?>? deliveryPcts,
}) {
  final base = DateTime.utc(2025, 1, 1);
  return [
    for (var i = 0; i < closes.length; i++)
      PriceObservation(
        tradeDate: base
            .add(Duration(days: i))
            .toIso8601String()
            .split('T')
            .first,
        close: closes[i],
        high: closes[i] + 1,
        low: closes[i] - 1 > 0 ? closes[i] - 1 : closes[i],
        volume: volumes != null ? volumes[i] : 1000,
        deliverablePct: deliveryPcts != null ? deliveryPcts[i] : null,
      ),
  ];
}

void main() {
  const returnsCalc = ReturnsCalculator();
  const maCalc = MovingAverageCalculator();
  const rsCalc = RelativeStrengthCalculator();
  const volCalc = VolumeCalculator();
  const breadthCalc = BreadthCalculator();
  const rotationCalc = SectorRotationCalculator();
  const regimeCalc = MarketRegimeCalculator();
  const validator = AnalyticsDataValidator();

  test('Returns match manually calculated rising, falling, and flat values', () {
    // 6 sessions: index 0..5 -> 1W = (last/first - 1)*100, 1D = (last/prev - 1)*100
    final rising = _seriesFromCloses([100, 102, 104, 106, 108, 120]);
    final r1d = returnsCalc.calculateReturn(
      identifier: 'TEST',
      asOfDate: rising.last.tradeDate,
      sortedObservations: rising,
      period: AnalyticsPeriod.d1,
    );
    final r1w = returnsCalc.calculateReturn(
      identifier: 'TEST',
      asOfDate: rising.last.tradeDate,
      sortedObservations: rising,
      period: AnalyticsPeriod.w1,
    );
    // Manual: ((120/108)-1)*100 = 11.1111%
    expect(r1d.value, 11.1111);
    // Manual: ((120/100)-1)*100 = 20.0%
    expect(r1w.value, 20.0);

    final falling = _seriesFromCloses([100, 90]);
    expect(
      returnsCalc
          .calculateReturn(
            identifier: 'TEST',
            asOfDate: falling.last.tradeDate,
            sortedObservations: falling,
            period: AnalyticsPeriod.d1,
          )
          .value,
      -10.0,
    );

    final flat = _seriesFromCloses([100, 100]);
    expect(
      returnsCalc
          .calculateReturn(
            identifier: 'TEST',
            asOfDate: flat.last.tradeDate,
            sortedObservations: flat,
            period: AnalyticsPeriod.d1,
          )
          .value,
      0.0,
    );

    // Insufficient history for 1M (21 sessions requires 22 observations).
    final r1m = returnsCalc.calculateReturn(
      identifier: 'TEST',
      asOfDate: rising.last.tradeDate,
      sortedObservations: rising,
      period: AnalyticsPeriod.m1,
    );
    expect(r1m.validity, AnalyticsValidity.insufficientHistory);
    expect(r1m.value, isNull);
  });

  test('Flags return affected by corporate action within lookback window', () {
    final series = _seriesFromCloses([100, 50]);
    final caDate = series.last.tradeDate;
    final ret = returnsCalc.calculateReturn(
      identifier: 'SPLIT',
      asOfDate: caDate,
      sortedObservations: series,
      period: AnalyticsPeriod.d1,
      corporateActionDates: [caDate],
    );
    expect(ret.validity, AnalyticsValidity.affectedByCorporateAction);
    expect(ret.value, -50.0);
  });

  test('SMA matches arithmetic mean and rejects insufficient history', () {
    final closes = List<double>.generate(20, (i) => (i + 1).toDouble());
    final obs = _seriesFromCloses(closes);
    // Manual: sum(1..20) / 20 = 210 / 20 = 10.5
    final sma20 = maCalc.calculateSma(
      identifier: 'TEST',
      asOfDate: obs.last.tradeDate,
      sortedObservations: obs,
      window: 20,
    );
    expect(sma20.isValid, isTrue);
    expect(sma20.value, 10.5);

    final sma50 = maCalc.calculateSma(
      identifier: 'TEST',
      asOfDate: obs.last.tradeDate,
      sortedObservations: obs,
      window: 50,
    );
    expect(sma50.validity, AnalyticsValidity.insufficientHistory);
    expect(sma50.value, isNull);
  });

  test('Validator drops invalid, non-positive, and duplicate observations', () {
    final raw = [
      const PriceObservation(
        tradeDate: '2025-01-01',
        close: 100,
        high: 105,
        low: 95,
        volume: 1000,
      ),
      const PriceObservation(
        tradeDate: '2025-01-01',
        close: 101,
        high: 105,
        low: 95,
        volume: 1000,
      ),
      const PriceObservation(
        tradeDate: '2025-01-02',
        close: -5,
        high: 10,
        low: -6,
        volume: 100,
      ),
      const PriceObservation(
        tradeDate: '2025-01-03',
        close: 110,
        high: 112,
        low: 108,
        volume: 2000,
      ),
    ];

    final sanitized = validator.sanitizeSeries(raw, asOfDate: '2025-01-03');
    expect(sanitized.observations.length, 2);
    expect(sanitized.duplicateDateCount, 1);
    expect(sanitized.invalidCount, 1);
    expect(sanitized.hasStaleLatestDate, isFalse);
  });

  test('Relative strength equals Stock Return minus Benchmark Return', () {
    final stock = _seriesFromCloses(
      List.generate(22, (i) => i == 21 ? 115 : 100),
    );
    final bench = _seriesFromCloses(
      List.generate(22, (i) => i == 21 ? 105 : 100),
    );
    final stockRet = returnsCalc.calculateReturn(
      identifier: 'STK',
      asOfDate: stock.last.tradeDate,
      sortedObservations: stock,
      period: AnalyticsPeriod.m1,
    );
    final benchRet = returnsCalc.calculateReturn(
      identifier: 'NIFTY 50',
      asOfDate: bench.last.tradeDate,
      sortedObservations: bench,
      period: AnalyticsPeriod.m1,
    );
    final rs = rsCalc.calculateSpread(
      identifier: 'STK',
      asOfDate: stock.last.tradeDate,
      period: AnalyticsPeriod.m1,
      instrumentReturn: stockRet,
      benchmarkReturn: benchRet,
    );
    // Manual: 15.0 - 5.0 = 10.0
    expect(rs.value, 10.0);
    expect(rs.isValid, isTrue);
  });

  test('Volume ratio guards zero volume and delivery avg ignores nulls', () {
    final zeroVol = _seriesFromCloses(
      List.filled(20, 100),
      volumes: List.filled(20, 0),
    );
    final ratio = volCalc.volumeRatio(
      identifier: 'ZERO',
      asOfDate: zeroVol.last.tradeDate,
      sortedObservations: zeroVol,
    );
    expect(ratio.validity, AnalyticsValidity.divisionByZero);
    expect(ratio.value, isNull);

    final withDeliv = _seriesFromCloses(
      [100, 101, 102],
      deliveryPcts: [40.0, null, 60.0],
    );
    final avgDeliv = volCalc.averageDeliveryPct(
      identifier: 'DELIV',
      asOfDate: withDeliv.last.tradeDate,
      sortedObservations: withDeliv,
    );
    // Manual: (40 + 60) / 2 = 50.0 (NOT 100/3)
    expect(avgDeliv.value, 50.0);
  });

  test(
    'Breadth handles zero decliners and reports partial coverage honestly',
    () {
      final up = _seriesFromCloses([100, 105]);
      final flat = _seriesFromCloses([100, 100]);
      final date = up.last.tradeDate;

      final breadth = breadthCalc.calculate(
        universe: 'TEST_UNIVERSE',
        asOfDate: date,
        constituents: [
          BreadthConstituentInput(instrumentId: 1, sortedObservations: up),
          BreadthConstituentInput(instrumentId: 2, sortedObservations: flat),
          const BreadthConstituentInput(
            instrumentId: 3,
            sortedObservations: [],
          ),
          const BreadthConstituentInput(
            instrumentId: 4,
            sortedObservations: [],
            isExcluded: true,
          ),
        ],
      );

      expect(breadth.advancers, 1);
      expect(breadth.decliners, 0);
      expect(breadth.unchanged, 1);
      expect(breadth.advanceDeclineRatio, isNull);
      expect(breadth.advanceDeclineNote, contains('Undefined'));
      expect(breadth.coverage.totalConstituents, 4);
      expect(breadth.coverage.validObservations, 2);
      expect(breadth.coverage.missingPrices, 1);
      expect(breadth.coverage.excludedInstruments, 1);
      expect(breadth.coverage.coveragePct, 50.0);
    },
  );

  test('Sector rotation classifies all 4 RRG quadrants deterministically', () {
    const fullCoverage = DataCoverage(
      totalConstituents: 10,
      validObservations: 10,
      missingPrices: 0,
      insufficientHistory: 0,
      excludedInstruments: 0,
    );

    // Leading: rs=+5, mom=+2
    expect(
      rotationCalc
          .classify(
            sectorId: 1,
            sectorCode: 'A',
            sectorName: 'A',
            asOfDate: '2025-01-01',
            sectorCurrentReturnPct: 10,
            sectorPriorReturnPct: 8,
            benchmarkCurrentReturnPct: 5,
            benchmarkPriorReturnPct: 5,
            coverage: fullCoverage,
          )
          .state,
      SectorRotationState.leading,
    );
    // Weakening: rs=+5, mom=-2
    expect(
      rotationCalc
          .classify(
            sectorId: 2,
            sectorCode: 'B',
            sectorName: 'B',
            asOfDate: '2025-01-01',
            sectorCurrentReturnPct: 10,
            sectorPriorReturnPct: 12,
            benchmarkCurrentReturnPct: 5,
            benchmarkPriorReturnPct: 5,
            coverage: fullCoverage,
          )
          .state,
      SectorRotationState.weakening,
    );
    // Lagging: rs=-5, mom=-2
    expect(
      rotationCalc
          .classify(
            sectorId: 3,
            sectorCode: 'C',
            sectorName: 'C',
            asOfDate: '2025-01-01',
            sectorCurrentReturnPct: 0,
            sectorPriorReturnPct: 2,
            benchmarkCurrentReturnPct: 5,
            benchmarkPriorReturnPct: 5,
            coverage: fullCoverage,
          )
          .state,
      SectorRotationState.lagging,
    );
    // Improving: rs=-5, mom=+2
    expect(
      rotationCalc
          .classify(
            sectorId: 4,
            sectorCode: 'D',
            sectorName: 'D',
            asOfDate: '2025-01-01',
            sectorCurrentReturnPct: 0,
            sectorPriorReturnPct: -2,
            benchmarkCurrentReturnPct: 5,
            benchmarkPriorReturnPct: 5,
            coverage: fullCoverage,
          )
          .state,
      SectorRotationState.improving,
    );
  });

  test(
    'Market regime classifies broad bullish, narrow bullish, and broad bearish',
    () {
      expect(
        regimeCalc
            .classify(
              asOfDate: '2025-01-01',
              nifty50AboveSma50: true,
              nifty500AboveSma50: true,
              pctAboveSma50: 70,
              pctAboveSma200: 65,
              sectorPositivePct: 80,
              netNewHighs: 15,
            )
            .state,
        MarketRegimeState.broadBullish,
      );
      expect(
        regimeCalc
            .classify(
              asOfDate: '2025-01-01',
              nifty50AboveSma50: true,
              nifty500AboveSma50: true,
              pctAboveSma50: 40,
              pctAboveSma200: 45,
              sectorPositivePct: 30,
              netNewHighs: -5,
            )
            .state,
        MarketRegimeState.narrowBullish,
      );
      expect(
        regimeCalc
            .classify(
              asOfDate: '2025-01-01',
              nifty50AboveSma50: false,
              nifty500AboveSma50: false,
              pctAboveSma50: 25,
              pctAboveSma200: 30,
              sectorPositivePct: 20,
              netNewHighs: -20,
            )
            .state,
        MarketRegimeState.broadBearish,
      );
    },
  );
}
