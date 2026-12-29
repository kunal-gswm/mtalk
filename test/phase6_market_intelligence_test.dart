import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/data/adapters/models/financial_statement_model.dart';
import 'package:money_talks/domain/analytics/models/sector_rotation.dart';
import 'package:money_talks/domain/services/market_intelligence/industry_intelligence_service.dart';
import 'package:money_talks/domain/services/market_intelligence/market_intelligence_models.dart';
import 'package:money_talks/domain/services/market_intelligence/market_research_observation_service.dart';
import 'package:money_talks/domain/services/market_intelligence/rotation_transition_analyzer.dart';
import 'package:money_talks/domain/services/market_intelligence/sector_attribution_service.dart';
import 'package:money_talks/domain/services/market_intelligence/sector_fundamentals_aggregator.dart';

void main() {
  test('IndustryIntelligenceService compares industries to parent sector', () {
    const svc = IndustryIntelligenceService();
    final res = svc.compute(
      parentSectorCode: 'IT',
      asOfDate: '2026-12-29',
      periodLabel: '1M',
      parentSectorReturnPct: 5.0,
      constituents: const [
        IndustryConstituentMetric(
          instrumentId: 1,
          symbol: 'TCS',
          industryName: 'IT Services',
          returnPct: 8.0,
          aboveSma50: true,
        ),
        IndustryConstituentMetric(
          instrumentId: 2,
          symbol: 'INFY',
          industryName: 'IT Services',
          returnPct: 6.0,
          aboveSma50: true,
        ),
        IndustryConstituentMetric(
          instrumentId: 3,
          symbol: 'ERDC',
          industryName: 'Software Products',
          returnPct: 2.0,
          aboveSma50: false,
        ),
      ],
    );

    expect(res.length, 2);
    expect(res.first.industryName, 'IT Services');
    expect(res.first.avgReturnPct, 7.0);
    expect(res.first.relativeToParentSectorPct, 2.0);
    expect(res.first.outperformingParent, isTrue);
    expect(res.last.outperformingParent, isFalse);
  });

  test(
    'SectorAttributionService handles equal-weight and market-cap estimates',
    () {
      const svc = SectorAttributionService();
      const members = [
        IndustryConstituentMetric(
          instrumentId: 1,
          symbol: 'A',
          industryName: 'X',
          returnPct: 10.0,
          marketCapCrore: 300,
        ),
        IndustryConstituentMetric(
          instrumentId: 2,
          symbol: 'B',
          industryName: 'X',
          returnPct: 2.0,
          marketCapCrore: 100,
        ),
      ];

      final eq = svc.compute(sectorCode: 'S', constituents: members);
      expect(
        eq.methodology,
        AttributionWeightingMethodology.equalWeightedEstimate,
      );
      expect(eq.totalEstimatedReturnPct, 6.0); // (10 + 2) / 2

      final mcap = svc.compute(
        sectorCode: 'S',
        constituents: members,
        preferMarketCapWeighting: true,
      );
      expect(
        mcap.methodology,
        AttributionWeightingMethodology.marketCapWeightedEstimate,
      );
      expect(mcap.totalEstimatedReturnPct, 8.0); // 10*0.75 + 2*0.25

      // Falls back to equal-weighted when market cap is missing on any member.
      final fallback = svc.compute(
        sectorCode: 'S',
        preferMarketCapWeighting: true,
        constituents: const [
          IndustryConstituentMetric(
            instrumentId: 1,
            symbol: 'A',
            industryName: 'X',
            returnPct: 10.0,
            marketCapCrore: 300,
          ),
          IndustryConstituentMetric(
            instrumentId: 2,
            symbol: 'B',
            industryName: 'X',
            returnPct: 2.0,
          ),
        ],
      );
      expect(
        fallback.methodology,
        AttributionWeightingMethodology.equalWeightedEstimate,
      );
    },
  );

  test(
    'SectorFundamentalsAggregator uses medians and enforces scope/period',
    () {
      const agg = SectorFundamentalsAggregator();
      final res = agg.aggregate(
        groupName: 'IT',
        requiredScope: FinancialScope.consolidated,
        requiredPeriodType: 'FY',
        inputs: const [
          CompanyFundamentalInput(
            symbol: 'A',
            scope: FinancialScope.consolidated,
            periodType: 'FY',
            periodEnd: '2025-03-31',
            revenueGrowthPct: 10,
            roePct: 20,
            pat: 100,
          ),
          CompanyFundamentalInput(
            symbol: 'B',
            scope: FinancialScope.consolidated,
            periodType: 'FY',
            periodEnd: '2025-03-31',
            revenueGrowthPct: 12,
            roePct: 22,
            pat: 200,
          ),
          CompanyFundamentalInput(
            symbol: 'C',
            scope: FinancialScope.consolidated,
            periodType: 'FY',
            periodEnd: '2025-03-31',
            revenueGrowthPct: 90, // Outlier resisted by median!
            roePct: 50,
            pat: -10,
          ),
          // Incompatible standalone row must be excluded.
          CompanyFundamentalInput(
            symbol: 'D',
            scope: FinancialScope.standalone,
            periodType: 'FY',
            periodEnd: '2025-03-31',
            revenueGrowthPct: 500,
            pat: 999,
          ),
        ],
      );

      expect(res.includedCompanies, 3);
      expect(res.missingObservations, 1);
      expect(res.medianRevenueGrowthPct, 12.0);
      expect(res.medianRoePct, 22.0);
      expect(res.pctPositivePat, closeTo(66.6667, 0.01));
    },
  );

  test(
    'RotationTransitionAnalyzer classifies transitions deterministically',
    () {
      const analyzer = RotationTransitionAnalyzer();
      expect(
        analyzer
            .classify(
              sectorCode: 'IT',
              previous: SectorRotationState.improving,
              current: SectorRotationState.leading,
            )
            .transition,
        RotationTransitionType.enteringLeadership,
      );
      expect(
        analyzer
            .classify(
              sectorCode: 'IT',
              previous: SectorRotationState.leading,
              current: SectorRotationState.leading,
            )
            .transition,
        RotationTransitionType.persistentLeader,
      );
      expect(
        analyzer
            .classify(
              sectorCode: 'IT',
              previous: SectorRotationState.leading,
              current: SectorRotationState.weakening,
            )
            .transition,
        RotationTransitionType.losingLeadership,
      );
      expect(
        analyzer
            .classify(
              sectorCode: 'IT',
              previous: SectorRotationState.lagging,
              current: SectorRotationState.improving,
            )
            .transition,
        RotationTransitionType.recovering,
      );
    },
  );

  test(
    'MarketResearchObservationService emits traceable divergence & leadership notes',
    () {
      const svc = MarketResearchObservationService();
      final obs = svc.buildObservations(
        asOfDate: '2026-12-29',
        periodLabel: '63 sessions',
        sectorName: 'IT',
        sectorRsVsNiftyPct: 4.5,
        rotationState: SectorRotationState.leading,
        top3ConcentrationPct: 72.0,
        medianPatGrowthPct: -3.2,
        outperformingIndustriesCount: 2,
        coverageValid: 8,
        coverageTotal: 10,
      );

      expect(
        obs.any((o) => o.category == ObservationCategory.sectorRotation),
        isTrue,
      );
      expect(
        obs.any((o) => o.category == ObservationCategory.industryLeadership),
        isTrue,
      );
      expect(
        obs.any((o) => o.category == ObservationCategory.stockLeadership),
        isTrue,
      );
      expect(
        obs.any((o) => o.category == ObservationCategory.fundamentalDivergence),
        isTrue,
      );
      expect(obs.every((o) => o.coverageNote == '8/10 constituents'), isTrue);
    },
  );
}
