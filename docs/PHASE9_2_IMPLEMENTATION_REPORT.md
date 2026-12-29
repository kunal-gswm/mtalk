# Phase 9.2 — Implementation Report

**Status:** Completed (Drift schema remains `v3`, 30 tables; stopped before Phase 10).

## Changed Files
- `lib/data/repositories/screener_repository.dart`: Wired `CompanyValuationEngine`, `share_capital_history.outstandingShares`, `fcfYield`, `ebitdaGrowth`, and `epsGrowth`.
- `lib/features/company/presentation/company_detail_screen.dart`: Added `_HistoricalValuationCard` using `HistoricalValuationService`.
- `lib/data/repositories/portfolio_research_repository.dart`: Added `realizedPnl`, `totalFees`, and `totalReturn` computed from the chronological transaction ledger without double-counting.
- `lib/features/watchlist/presentation/portfolio_research_screen.dart`: Displayed Invested, Market Value, Unrealized P&L, Realized P&L, Total Fees, and Total Return.
- `lib/features/watchlist/presentation/saved_screen.dart`: Completed full in-app Investment Thesis lifecycle (search, status filter chips including `Archived`, create dialog, detail/edit/status/history/delete dialog).
- `test/phase9_2_workflow_completion_test.dart`: Added integration & accounting verification tests.
