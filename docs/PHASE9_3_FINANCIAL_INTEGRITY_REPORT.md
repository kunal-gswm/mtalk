# Phase 9.3 — Financial Integrity Report

- **Financial Statements:** Strict separation of `STANDALONE` vs `CONSOLIDATED`, `periodType`, `currency`, and `unit`. Missing line items remain `null` (never zero). Single-quarter filings (`Q*`) are never silently annualized by `CompanyValuationEngine`.
- **Cross-Module Metric Consistency:** `ScreenerRepository.screenAdvanced`, `CompanyIntelligenceRepository`, and `PeerComparisonScreen` share `CompanyFinancialAnalyzer` and `CompanyValuationEngine` using canonical line codes (`REVENUE`, `PAT`, `PBT`, `FINANCE_COSTS`, `DEPRECIATION`, `TOTAL_EQUITY`, `BORROWINGS`, `CASH_AND_EQUIVALENTS`, `OCF`, `CAPEX`, `BASIC_EPS`).
- **Corporate Actions & Price Adjustments:** Raw OHLCV in `daily_prices` remains immutable. Split/bonus adjustments and total-return dividend adjustments remain explicitly separated in `AdjustedPriceEngine`.
- **Portfolio Accounting:** Weighted-average cost with `BUY` fees in cost basis, `SELL` fees deducted from realized P&L, oversell rejected atomically inside SQLite transactions, and zero double-counting between realized and unrealized P&L.
- **Drift Schema `v3`:** All 30 tables unchanged; foreign keys enforced (`PRAGMA foreign_keys = ON`).
