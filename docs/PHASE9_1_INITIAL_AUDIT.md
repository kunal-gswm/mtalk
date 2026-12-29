# Phase 9.1 — Initial Audit

**Date:** 2026-12-29  
**Baseline:** Phase 9 complete, Drift schema `v3` (30 tables), `flutter analyze` 0 issues, `flutter test` 92/92 passed, `flutter build apk --debug` succeeded.

## 1. Defects & Integration Gaps Identified

| ID | Area | Severity | Finding |
|---|---|---|---|
| **D1** | `ScreenerRepository.screenAdvanced` | High | Only market + shareholding metrics are populated from SQLite. Valuation (`pe`, `pb`, `ps`, `evToEbitda`, etc.), financial quality, growth, `rsSector`, and `promoterChangeQoq` are not yet mapped from `financial_periods`/`financial_line_items` or `shareholding_periods`. Also, `universeType == sector/industry/watchlist` with an invalid/null `universeRef` silently falls through to all equities instead of returning empty or reporting invalid filter. |
| **D2** | `PortfolioResearchRepository` | High | `recordTransaction` silently clamps oversells (`tx.quantity > qty ? qty : tx.quantity`) and ignores `SELL` when `qty <= 0` instead of throwing an error to prevent invalid negative holdings. It also does not reject negative `fees` or validate ISO `tradeDate` format. |
| **D3** | `PortfolioResearchScreen` | Medium | Users can create and delete portfolios, but there is **no UI workflow** to add manual `BUY`/`SELL` transactions from the screen. |
| **D4** | `InvestmentThesisRepository` | Medium | Missing `editThesis(...)` method to update `title`, `summary`, `keyDrivers`, `keyRisks`, `invalidationCriteria`, and `nextReviewDate` while preserving chronological `thesis_updates` history. |
| **D5** | `SavedScreen` | Medium | `InvestmentThesisRepository` is not wired into the `/saved` UI yet, so theses cannot be created, viewed, filtered, or updated from the app UI. |
| **D6** | `HistoricalValuationService` | Medium | Tie-breaking when two filings share the same `effectiveAvailableDate` should sort by `periodEnd` ascending so the latest period wins deterministically. Also, `HistoricalValuationService` is pure-Dart tested only and not yet surfaced in `CompanyIntelligenceRepository` / UI (must be documented honestly as service-level complete, UI integration pending or wired lightly). |
| **D7** | `FinancialQualityService` | Low | `_evaluateGrowth` used `(patGrowth ?? 0) >= 10` (safe only because `0 < 10`, but cleaner and more explicit as `patGrowth != null && patGrowth >= 10`). |
| **D8** | `Database Migration` | High | No dedicated test constructs a real SQLite **`v2`** database (`PRAGMA user_version = 2` with populated rows) and upgrades it to **`v3`** to prove non-destructive migration of existing `v2` data. |
| **D9** | `PeerComparisonService` | Low | Does not guard against duplicate symbols in the input list (which would collide in `valuesBySymbol` map keys). |
| **D10** | `PortfolioResearchRepository` | Low | Same-date transactions order by `id ASC`; if a `BUY` and `SELL` happen on the same date, recording order determines cost basis. Documented explicitly. |

## 2. Verification Classification

- **Unit tests:** Pure-Dart calculators and validators.
- **Repository integration tests:** File-backed SQLite databases with close/reopen.
- **Workflow tests:** End-to-end flows across repositories/services/screens.
- **Real-data smoke tests:** Previously validated NSE formats (`test/phase7_2_real_data_validation_test.dart`, `test/phase4_2_xbrl_test.dart`, etc.).
- **Android device runtime:** Not executed in this environment (no attached device/AVD). Explicitly marked unverified.
