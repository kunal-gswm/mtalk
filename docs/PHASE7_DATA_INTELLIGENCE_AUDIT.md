# MoneyTalks — Phase 7 Data Intelligence Audit

**Date:** 2026-12-29  
**Schema Version:** Drift `v1` (reused; proposed v2 tables documented for future persistence)

- **Verified live public APIs (HTTP 200, no cookies):**
  - `https://www.nseindia.com/api/corporates-corporateActions?index=equities` (7 rows on inspection day).
  - `https://www.nseindia.com/api/corporate-share-holdings-master?index=equities` (2,383 rows on inspection day, linking to `SHP_*.xml`).
- **Implemented:** `NseShareholdingAdapter`, `NseCorporateActionsAdapter`, `AdjustedPriceEngine`, `ShareCapitalSnapshot`, `Phase7ValuationCalculator`, and `Phase7AnomalyDetector`.
- **Proposed future schema v2 tables (if long-term SQLite history of ownership/share count is needed):** `shareholding_periods`, `shareholding_line_items`, `share_capital_history`, `corporate_action_adjustments`, `dividend_history`, `valuation_snapshots`, `industry_financial_metrics`.
