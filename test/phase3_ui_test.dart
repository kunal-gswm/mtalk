import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/core/theme/app_theme.dart';
import 'package:money_talks/data/repositories/intelligence_repository.dart';
import 'package:money_talks/domain/analytics/models/analytics_result.dart';
import 'package:money_talks/domain/analytics/models/market_breadth.dart';
import 'package:money_talks/domain/analytics/models/sector_performance.dart';
import 'package:money_talks/domain/analytics/models/sector_rotation.dart';
import 'package:money_talks/features/market/presentation/market_screen.dart';
import 'package:money_talks/features/market/providers/market_providers.dart';
import 'package:money_talks/features/sectors/presentation/sector_detail_screen.dart';
import 'package:money_talks/features/sectors/presentation/sectors_screen.dart';
import 'package:money_talks/features/sectors/providers/sectors_providers.dart';
import 'package:money_talks/shared/components/financial_charts.dart';

MarketOverviewData _sampleOverview({bool isStale = false}) {
  const cov = DataCoverage(
    totalConstituents: 100,
    validObservations: 80,
    missingPrices: 20,
    insufficientHistory: 0,
    excludedInstruments: 0,
  );
  return MarketOverviewData(
    latestTradeDate: '2025-01-02',
    lastSuccessfulSyncAt: DateTime.utc(2025, 1, 2, 18),
    isStale: isStale,
    hasAnyData: true,
    totalStoredInstruments: 100,
    totalStoredPrices: 500,
    indices: const [
      IndexSummaryItem(
        instrumentId: 1,
        symbol: 'NIFTY 50',
        name: 'Nifty 50',
        asOfDate: '2025-01-02',
        latestClose: 24188.65,
        return1dPct: 1.25,
        return1mPct: 3.40,
      ),
    ],
    breadth: const MarketBreadthSnapshot(
      universe: 'NSE_EQUITIES',
      asOfDate: '2025-01-02',
      metricVersion: 'v2.0',
      advancers: 55,
      decliners: 20,
      unchanged: 5,
      advancePct: 68.75,
      declinePct: 25.0,
      advanceDeclineRatio: 2.75,
      advanceDeclineNote: null,
      pctAboveSma20: 62.5,
      pctAboveSma50: 64.0,
      pctAboveSma200: 58.0,
      new52wHighs: 12,
      new52wLows: 3,
      coverage: cov,
      sma20Coverage: cov,
      sma50Coverage: cov,
      sma200Coverage: cov,
      highLowCoverage: cov,
      validity: AnalyticsValidity.valid,
    ),
    regime: const MarketRegimeSnapshot(
      asOfDate: '2025-01-02',
      metricVersion: 'v2.0',
      state: MarketRegimeState.broadBullish,
      rationale: 'Index trend constructive with broad participation.',
      nifty50AboveSma50: true,
      nifty500AboveSma50: true,
      pctAboveSma50: 64.0,
      pctAboveSma200: 58.0,
      sectorPositivePct: 75.0,
      netNewHighs: 9,
      validity: AnalyticsValidity.valid,
    ),
    participation: const MarketParticipationSummary(
      totalSectorsWithData: 4,
      outperformingSectors: 3,
      underperformingSectors: 1,
      strongestSectorName: 'IT',
      strongestSectorReturnPct: 6.2,
      weakestSectorName: 'Metal',
      weakestSectorReturnPct: -2.1,
    ),
  );
}

SectorSummaryItem _sampleSector() {
  const cov = DataCoverage(
    totalConstituents: 10,
    validObservations: 8,
    missingPrices: 2,
    insufficientHistory: 0,
    excludedInstruments: 0,
  );
  AnalyticsValue<double> val(String p, double v) => AnalyticsValue(
    identifier: 'IT',
    asOfDate: '2025-01-02',
    period: p,
    value: v,
    coverage: cov,
    version: 'v2.0',
    validity: AnalyticsValidity.valid,
  );

  return SectorSummaryItem(
    constituentCount: 10,
    performance: SectorPerformanceSnapshot(
      sectorId: 1,
      sectorCode: 'IT',
      sectorName: 'Information Technology',
      asOfDate: '2025-01-02',
      metricVersion: 'v2.0',
      methodology: SectorCalculationMethodology.equalWeightedConstituents,
      returns: {
        AnalyticsPeriod.d1: val('1D', 1.5),
        AnalyticsPeriod.w1: val('1W', 2.2),
        AnalyticsPeriod.m1: val('1M', 5.8),
        AnalyticsPeriod.m3: val('3M', 9.4),
        AnalyticsPeriod.m6: val('6M', 14.0),
        AnalyticsPeriod.y1: val('1Y', 22.1),
      },
      relativeStrengthVsNifty50: {
        AnalyticsPeriod.m1: val('RS_1M', 2.4),
        AnalyticsPeriod.m3: val('RS_3M', 4.1),
        AnalyticsPeriod.m6: val('RS_6M', 6.0),
      },
      advancers: 7,
      decliners: 1,
      unchanged: 0,
      pctAboveSma50: 75.0,
      pctAboveSma200: 62.5,
      avgVolumeRatio20d: null,
      coverage: cov,
      validity: AnalyticsValidity.valid,
    ),
    rotation: const SectorRotationSnapshot(
      sectorId: 1,
      sectorCode: 'IT',
      sectorName: 'Information Technology',
      asOfDate: '2025-01-02',
      methodologyVersion: 'rrg_spread_v1',
      state: SectorRotationState.leading,
      rsSpreadPct: 4.1,
      rsMomentumPct: 1.8,
      normalizedRs: 104.1,
      normalizedMomentum: 101.8,
      rsLookbackSessions: 63,
      momentumLookbackSessions: 21,
      coverage: cov,
      validity: AnalyticsValidity.valid,
    ),
  );
}

void main() {
  testWidgets('MarketScreen renders indices, breadth, coverage, and regime', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          marketOverviewProvider.overrideWith(
            (ref) async => _sampleOverview(isStale: true),
          ),
        ],
        child: MaterialApp(theme: AppTheme.dark, home: const MarketScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('STALE EOD'), findsOneWidget);
    expect(find.text('NIFTY 50'), findsOneWidget);
    expect(find.text('24188.65'), findsOneWidget);
    expect(find.text('Coverage: 80/100 (80%)'), findsOneWidget);
    expect(find.text('BROAD BULLISH PARTICIPATION'), findsOneWidget);
  });

  testWidgets('MarketScreen renders error state with retry action', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          marketOverviewProvider.overrideWith(
            (ref) async => throw StateError('db offline'),
          ),
        ],
        child: MaterialApp(theme: AppTheme.dark, home: const MarketScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Failed to Load Market Overview'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('SectorsScreen renders rotation chart and leaderboard', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sectorSummariesProvider.overrideWith(
            (ref) async => [_sampleSector()],
          ),
        ],
        child: MaterialApp(theme: AppTheme.dark, home: const SectorsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Information Technology'), findsOneWidget);
    expect(find.text('Leading'), findsWidgets);
    expect(find.text('80%'), findsOneWidget);
  });

  testWidgets(
    'SectorDetailScreen shows methodology, chart, and missing values as —',
    (tester) async {
      final detail = SectorDetailData(
        summary: _sampleSector(),
        constituents: const [
          SectorConstituentItem(
            instrumentId: 10,
            symbol: 'TCS',
            companyName: 'TCS Test',
            latestClose: 4100.5,
            return1dPct: 1.2,
            return1mPct: 4.5,
            rs3mVsNifty: null, // Should render '—', NOT 0.0
            volumeRatio20d: null,
            deliveryPct: null,
          ),
        ],
        priceSeries: const [
          PriceObservation(
            tradeDate: '2025-01-01',
            close: 100,
            high: 102,
            low: 99,
            volume: 1000,
          ),
          PriceObservation(
            tradeDate: '2025-01-02',
            close: 105,
            high: 106,
            low: 100,
            volume: 1200,
          ),
        ],
        benchmarkSeries: const [],
        sourceLabel: 'test_fixture · EQUAL_WEIGHTED_CONSTITUENTS',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sectorDetailProvider(1).overrideWith((ref) async => detail),
          ],
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const SectorDetailScreen(sectorId: 1),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('EQUAL_WEIGHTED_CONSTITUENTS'), findsOneWidget);
      expect(find.byType(EodLineChart), findsOneWidget);
      await tester.scrollUntilVisible(find.text('TCS · TCS Test'), 200);
      expect(find.text('TCS · TCS Test'), findsOneWidget);
      expect(find.text('—'), findsWidgets);
    },
  );
}
