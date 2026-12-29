# MoneyTalks — Phase 5 Company Intelligence Audit

**Date:** 2026-12-29  
**Schema Version:** Drift `v1` (reused without breaking migration)

## Reusable Existing Components
- `instruments`, `sectors`, `industries`, `instrument_classifications` — identity & peer grouping.
- `daily_prices` — immutable EOD OHLCV and `EodLineChart` / `VolumeBarChart`.
- `financial_periods`, `financial_line_items` — scope- and unit-safe XBRL financials.
- `FundamentalRatiosCalculator` — shared growth, margin, D/E, ROE, ROCE formulas.
- `corporate_events`, `news_articles`, `news_entities` — company-linked events & RSS metadata.
- `research_notes` — already defined in Drift `v1` for local thesis/catalyst/risk notes.

## Missing Functionality Implemented in Phase 5
- Pure-Dart `CompanyFinancialAnalyzer` (profitability, balance sheet, cash flow quality).
- `CompanyValuationEngine` (scope/period-safe P/E, P/B, P/S, EV, EV/EBITDA, yields).
- Deterministic `CompanyResearchSummaryService` (no LLM; traceable Strengths, Risks, Data Limitations).
- `CompanyDataQualityService` (`COMPLETE` / `PARTIAL` / `STALE` / `UNAVAILABLE`).
- `CompanyIntelligenceRepository` with full local `research_notes` CRUD.
- Full 9-section grey neomorphic `CompanyDetailScreen` replacing the Phase 3 stub.
