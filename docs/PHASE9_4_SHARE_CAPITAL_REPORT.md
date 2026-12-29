# Phase 9.4 — Share Capital Report

- `share_capital_history` already separates `issuedEquityShares` vs `outstandingShares` with `effectiveDate`, `filingDate`, `source`, `sourceUrl`, `retrievalTimestamp`, and `isDerived`.
- `PointInTimeFinancialService.selectShareCapitalAsOf` enforces `filingDate <= asOfDate`, keeps `effectiveDate` and `filingDate` distinct, and never infers `outstandingShares` from `issuedEquityShares`.
- Current share counts are never retroactively reused for historical valuation.
