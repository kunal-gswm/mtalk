import '../../analytics/models/sector_rotation.dart';
import 'market_intelligence_models.dart';

/// Generates deterministic, traceable market research observations (no LLM).
class MarketResearchObservationService {
  const MarketResearchObservationService();

  List<MarketResearchObservation> buildObservations({
    required String asOfDate,
    required String periodLabel,
    String? sectorName,
    double? sectorRsVsNiftyPct,
    SectorRotationState? rotationState,
    double? pctAboveSma50,
    double? top3ConcentrationPct,
    double? medianPatGrowthPct,
    int? outperformingIndustriesCount,
    int? coverageValid,
    int? coverageTotal,
    String provenance = 'analytics_engine_v2',
  }) {
    final obs = <MarketResearchObservation>[];
    final coverageNote = (coverageValid != null && coverageTotal != null)
        ? '$coverageValid/$coverageTotal constituents'
        : 'Coverage unavailable';

    if (sectorName != null && sectorRsVsNiftyPct != null) {
      final verb = sectorRsVsNiftyPct >= 0 ? 'outperformed' : 'underperformed';
      obs.add(
        MarketResearchObservation(
          category: ObservationCategory.sectorRotation,
          entities: [sectorName, 'NIFTY 50'],
          statement:
              '$sectorName $verb Nifty 50 by ${sectorRsVsNiftyPct.abs().toStringAsFixed(2)}% over $periodLabel.',
          supportingMetrics:
              'RS spread = ${sectorRsVsNiftyPct.toStringAsFixed(2)}%, Rotation = ${rotationState?.label ?? 'N/A'}',
          period: '$periodLabel ending $asOfDate',
          coverageNote: coverageNote,
          provenance: provenance,
        ),
      );
    }

    if (outperformingIndustriesCount != null &&
        outperformingIndustriesCount > 0 &&
        sectorName != null) {
      obs.add(
        MarketResearchObservation(
          category: ObservationCategory.industryLeadership,
          entities: [sectorName],
          statement:
              '$outperformingIndustriesCount industry group(s) outperformed $sectorName.',
          supportingMetrics:
              'outperformingIndustries=$outperformingIndustriesCount',
          period: '$periodLabel ending $asOfDate',
          coverageNote: coverageNote,
          provenance: provenance,
        ),
      );
    }

    if (top3ConcentrationPct != null && top3ConcentrationPct >= 60.0) {
      obs.add(
        MarketResearchObservation(
          category: ObservationCategory.stockLeadership,
          entities: [?sectorName],
          statement:
              'Sector leadership is concentrated: top 3 constituents account for ${top3ConcentrationPct.toStringAsFixed(1)}% of positive estimated contribution.',
          supportingMetrics:
              'top3Concentration=${top3ConcentrationPct.toStringAsFixed(1)}%',
          period: '$periodLabel ending $asOfDate',
          coverageNote: coverageNote,
          provenance: provenance,
        ),
      );
    }

    if (sectorRsVsNiftyPct != null &&
        sectorRsVsNiftyPct > 0 &&
        medianPatGrowthPct != null &&
        medianPatGrowthPct < 0) {
      obs.add(
        MarketResearchObservation(
          category: ObservationCategory.fundamentalDivergence,
          entities: [?sectorName],
          statement:
              'Price-fundamental divergence: relative price strength is positive while median PAT growth is negative (${medianPatGrowthPct.toStringAsFixed(2)}%).',
          supportingMetrics:
              'RS=${sectorRsVsNiftyPct.toStringAsFixed(2)}%, medianPatGrowth=${medianPatGrowthPct.toStringAsFixed(2)}%',
          period: '$periodLabel ending $asOfDate',
          coverageNote: coverageNote,
          provenance: provenance,
        ),
      );
    }

    if (pctAboveSma50 != null &&
        sectorRsVsNiftyPct != null &&
        sectorRsVsNiftyPct < 0 &&
        pctAboveSma50 >= 55.0) {
      obs.add(
        MarketResearchObservation(
          category: ObservationCategory.marketStructure,
          entities: [?sectorName],
          statement:
              'Breadth remains constructive (${pctAboveSma50.toStringAsFixed(1)}% above SMA50) while relative strength remains negative.',
          supportingMetrics:
              'pctAboveSma50=${pctAboveSma50.toStringAsFixed(1)}%, RS=${sectorRsVsNiftyPct.toStringAsFixed(2)}%',
          period: '$periodLabel ending $asOfDate',
          coverageNote: coverageNote,
          provenance: provenance,
        ),
      );
    }

    return obs;
  }
}
