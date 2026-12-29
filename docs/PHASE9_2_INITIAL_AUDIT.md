# Phase 9.2 — Initial Audit

**Date:** 2026-12-29  
**Baseline:** Phase 9.1 complete, Drift schema `v3` (30 tables), `flutter analyze` 0 issues, `flutter test` 101/101 passed, debug APK built cleanly.

## Confirmed Remaining Gaps from Phase 9.1
1. **Advanced Screener (`ScreenerRepository.screenAdvanced`):**
   - Valuation (`pe`, `pb`, `ps`, `evToEbitda`, `earningsYield`, `fcfYield`, `marketCap`) and `ebitdaGrowth`/`epsGrowth` are not yet wired even when persisted `financial_periods` (annual/non-quarterly) and `share_capital_history.outstandingShares` exist.
   - `revenueCagr3y`, `revenueCagr5y`, `dividendYield`, `evToEbit`, and `rsSector` lack complete persisted inputs and must remain explicitly `null`.
2. **Historical Valuation UI:**
   - `HistoricalValuationService` exists and is unit-tested, but is not yet rendered inside `CompanyDetailScreen`.
3. **Portfolio Realized P&L & Fee Accounting:**
   - `portfolio_transactions` already stores `fees` for both `BUY` and `SELL`.
   - `PortfolioResearchRepository` includes `BUY` fees in cost basis (`invested += qty * price + fees`) but does not compute or expose `realizedPnl`, `totalFees`, or `totalReturn` (net of `SELL` fees).
   - No database schema change is required — Drift stays at `v3` (30 tables).
4. **Investment Thesis UI (`SavedScreen`):**
   - Currently read-only list of persisted theses. Missing: search/filter (including `Archived`), create thesis dialog, edit fields dialog (`title`, `summary`, `keyDrivers`, `keyRisks`, `invalidationCriteria`, `nextReviewDate`), status transition dialog, add update note, chronological history viewer, and delete confirmation.
