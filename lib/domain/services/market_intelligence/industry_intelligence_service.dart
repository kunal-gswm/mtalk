import '../../analytics/models/analytics_result.dart';
import 'market_intelligence_models.dart';

/// Groups constituents by industry and compares performance & breadth against
/// their parent sector without inventing missing classifications.
class IndustryIntelligenceService {
  const IndustryIntelligenceService();

  List<IndustryIntelligenceSnapshot> compute({
    required String parentSectorCode,
    required String asOfDate,
    required String periodLabel,
    required double? parentSectorReturnPct,
    required List<IndustryConstituentMetric> constituents,
  }) {
    final grouped = <String, List<IndustryConstituentMetric>>{};
    for (final c in constituents) {
      final key = c.industryName.trim();
      if (key.isEmpty) continue;
      grouped.putIfAbsent(key, () => []).add(c);
    }

    final results = <IndustryIntelligenceSnapshot>[];
    for (final entry in grouped.entries) {
      final members = entry.value;
      var retSum = 0.0;
      var retCount = 0;
      var adv = 0;
      var dec = 0;
      var above50 = 0;
      var valid50 = 0;

      for (final m in members) {
        if (m.returnPct != null && m.returnPct!.isFinite) {
          retSum += m.returnPct!;
          retCount++;
          if (m.returnPct! > 0) {
            adv++;
          } else if (m.returnPct! < 0) {
            dec++;
          }
        }
        if (m.aboveSma50 != null) {
          valid50++;
          if (m.aboveSma50!) above50++;
        }
      }

      final avgRet = retCount > 0 ? roundMetric(retSum / retCount) : null;
      final relToParent = (avgRet != null && parentSectorReturnPct != null)
          ? roundMetric(avgRet - parentSectorReturnPct)
          : null;

      results.add(
        IndustryIntelligenceSnapshot(
          industryName: entry.key,
          parentSectorCode: parentSectorCode,
          asOfDate: asOfDate,
          periodLabel: periodLabel,
          avgReturnPct: avgRet,
          relativeToParentSectorPct: relToParent,
          pctAboveSma50: valid50 > 0
              ? roundMetric((above50 / valid50) * 100.0)
              : null,
          advancers: adv,
          decliners: dec,
          outperformingParent: relToParent != null ? relToParent > 0 : null,
          coverage: DataCoverage(
            totalConstituents: members.length,
            validObservations: retCount,
            missingPrices: members.length - retCount,
            insufficientHistory: 0,
            excludedInstruments: 0,
          ),
        ),
      );
    }

    results.sort(
      (a, b) => (b.avgReturnPct ?? double.negativeInfinity).compareTo(
        a.avgReturnPct ?? double.negativeInfinity,
      ),
    );
    return results;
  }
}
