# Phase 9 — Initial Audit

**Date:** 2026-12-29  
**Baseline:** Phases 0–8 completed (Drift schema `v2`, 24 tables, 83/83 tests passing, `flutter analyze` 0 issues)

## 1. Audited Components

- `lib/data/repositories/screener_repository.dart`:
  - Currently supports only `query`, `sectorId`, `minClose`, `minReturn1dPct`, and sorting by `symbol`, `close`, `return1d`, `volume`.
  - Runs per-instrument `daily_prices` queries in a Dart loop (`limit(2)`).
  - No valuation, quality, growth, market-trend, moving-average, relative-strength, or ownership filters.
  - No AND/OR condition grouping, pagination, match metadata, or saved strategies.
- `lib/data/repositories/watchlist_repository.dart`:
  - Full CRUD for `watchlists` and `watchlist_items`, plus basic read-only search over `research_notes`.
  - No structured investment thesis lifecycle (status, conviction/review metadata, chronological update log) and no manual portfolio tracking.
- `lib/data/repositories/company_intelligence_repository.dart` & `lib/domain/services/company_intelligence/`:
  - Strong reusable calculators for profitability, balance sheet, cash flow, valuation (`CompanyValuationEngine`), summary, and data quality.
  - `FinancialPeriodSummary` strictly preserves `periodEnd`, `periodType`, `scope` (`standalone`/`consolidated`), `currency`, `unit`, and `lineItems`.
  - Missing: historical point-in-time valuation series/percentiles, structured multi-company peer comparison (2–6 companies with strict period/scope/unit matching), and a dedicated multi-pillar financial quality evaluator.
- `lib/core/database/app_database.dart` (Schema `v2`, 24 tables):
  - Has `instruments`, `sectors`, `industries`, `instrument_classifications`, `index_constituents`, `daily_prices`, `corporate_actions`, `stock_metrics`, `sector_metrics`, `market_metrics`, `financial_periods`, `financial_line_items`, `news_articles`, `news_entities`, `corporate_events`, `watchlists`, `watchlist_items`, `research_notes`, `sync_logs`, `app_metadata`, `shareholding_periods`, `shareholding_line_items`, `corporate_action_adjustments`, `share_capital_history`.
  - **Missing persistence for Phase 9:**
    1. Saved screening strategies (Workstream B).
    2. Structured investment theses & chronological thesis updates (Workstream F).
    3. Manual research portfolios, positions, and purchase/sale transactions (Workstream G).
- `lib/core/config/app_router.dart`:
  - 5 primary shell tabs: `/market`, `/sectors`, `/discover`, `/news`, `/saved`.
  - Secondary routes: `/settings`, `/sectors/:sectorId`, `/company/:symbol`.
  - Phase 9 keeps the 5 primary tabs intact and adds secondary routes `/compare` (Peer Comparison) and `/portfolio` (Portfolio Research).

## 2. Schema Decision: Drift `v3` Migration

Adding 6 non-destructive tables in `lib/core/database/tables/phase9_tables.dart` is genuinely required to persist Workstreams B, F, and G across app restarts:

1. `saved_screening_strategies`
2. `investment_theses`
3. `thesis_updates`
4. `research_portfolios`
5. `portfolio_positions`
6. `portfolio_transactions`

Existing `v1` and `v2` tables remain completely unchanged.

## 3. Data Integrity & Scope Constraints

- Zero fabricated data, zero paid APIs, zero broker integrations, zero hosted backends.
- No buy/sell recommendations or LLM-generated advice.
- Never mix standalone and consolidated financials or incompatible reporting periods/units.
- Never treat missing values (especially missing ownership disclosures) as zero.
- Point-in-time historical valuation must never use future financial filings (no look-ahead bias).
