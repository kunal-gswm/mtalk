# MoneyTalks — Phase 6 Market Intelligence Audit

**Date:** 2026-12-29  
**Schema Version:** Drift `v1` (reused without breaking migration)

## Reused Existing Components
- Phase 2 `ReturnsCalculator`, `MovingAverageCalculator`, `RelativeStrengthCalculator`, `BreadthCalculator`, `SectorRotationCalculator` (`rrg_spread_v1`), `MarketRegimeCalculator`.
- Phase 3 `MarketScreen`, `SectorsScreen`, `SectorDetailScreen`, `SectorRotationChart`, `EodLineChart`.
- Phase 5 `CompanyFinancialAnalyzer`, `CompanyValuationEngine`, `CompanyIntelligenceRepository`.

## Added in Phase 6 (Zero Duplication)
- `lib/domain/services/market_intelligence/` pure-Dart engines:
  - Industry-level intelligence & parent-sector comparison.
  - Transparent equal-weighted / market-cap-weighted estimated attribution (never mislabelled as official NSE index contribution).
  - Outlier-resistant **median** sector/industry fundamental aggregation (scope & period safe).
  - Rotation classification transition detector.
  - Deterministic leadership-quality & market research observation service.
