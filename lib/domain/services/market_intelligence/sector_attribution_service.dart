import '../../analytics/models/analytics_result.dart';
import 'market_intelligence_models.dart';

/// Computes transparent constituent attribution and leadership concentration.
/// Never claims official NSE index attribution when official weights are absent.
class SectorAttributionService {
  const SectorAttributionService();

  SectorAttributionResult compute({
    required String sectorCode,
    required List<IndustryConstituentMetric> constituents,
    bool preferMarketCapWeighting = false,
  }) {
    final withRet = constituents
        .where((c) => c.returnPct != null && c.returnPct!.isFinite)
        .toList();
    final missing = constituents.length - withRet.length;

    if (withRet.isEmpty) {
      return SectorAttributionResult(
        sectorCode: sectorCode,
        methodology: AttributionWeightingMethodology.equalWeightedEstimate,
        totalEstimatedReturnPct: null,
        top3ConcentrationPct: null,
        contributions: const [],
        missingCount: missing,
      );
    }

    final canUseMcap =
        preferMarketCapWeighting &&
        withRet.every((c) => c.marketCapCrore != null && c.marketCapCrore! > 0);
    final methodology = canUseMcap
        ? AttributionWeightingMethodology.marketCapWeightedEstimate
        : AttributionWeightingMethodology.equalWeightedEstimate;

    final totalWeight = canUseMcap
        ? withRet.fold<double>(0, (s, c) => s + c.marketCapCrore!)
        : withRet.length.toDouble();

    final contributions = <ConstituentContributionItem>[];
    var totalContrib = 0.0;
    var positiveSum = 0.0;

    for (final c in withRet) {
      final rawW = canUseMcap ? c.marketCapCrore! : 1.0;
      final weightFrac = rawW / totalWeight;
      final contrib = roundMetric(c.returnPct! * weightFrac);
      totalContrib += contrib;
      if (contrib > 0) positiveSum += contrib;

      contributions.add(
        ConstituentContributionItem(
          symbol: c.symbol,
          returnPct: roundMetric(c.returnPct!),
          weightPct: roundMetric(weightFrac * 100.0),
          contributionPct: contrib,
          methodology: methodology,
        ),
      );
    }

    contributions.sort(
      (a, b) => b.contributionPct.compareTo(a.contributionPct),
    );

    final top3Pos = contributions
        .where((c) => c.contributionPct > 0)
        .take(3)
        .fold<double>(0, (s, c) => s + c.contributionPct);
    final concentration = positiveSum > 0
        ? roundMetric((top3Pos / positiveSum) * 100.0)
        : null;

    return SectorAttributionResult(
      sectorCode: sectorCode,
      methodology: methodology,
      totalEstimatedReturnPct: roundMetric(totalContrib),
      top3ConcentrationPct: concentration,
      contributions: contributions,
      missingCount: missing,
    );
  }
}
