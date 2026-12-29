# Phase 9.1 — Financial Correctness Report

## 1. Advanced Screener (`ScreenerRepository.screenAdvanced`)
- **Fixed (D1):** Invalid or null `universeRef` for `marketIndex`, `sector`, `industry`, and `watchlist` now resolves to an empty match set rather than silently falling back to all equities.
- **Verified:** Market (`close`, `return1d/1m/3m/6m/1y`, `rsNifty50`, `priceVsSma20/50/200`, `volume`, `volumeRatio`), shareholding (`promoterHolding`, `fiiHolding`, `diiHolding`, `publicHolding`, `promoterPledge`, `promoterChangeQoq`), and persisted financial quality/growth metrics (`operatingMargin`, `netProfitMargin`, `roe`, `roce`, `assetTurnover`, `interestCoverage`, `debtToEquity`, `currentRatio`, `operatingCashFlow`, `freeCashFlow`, `ocfToPat`, `revenueGrowthYoy`, `profitGrowthYoy`) now map directly from SQLite via `CompanyFinancialAnalyzer`.
- **Missing-value invariant:** Missing disclosures remain `null` and are excluded by default (`includeMissing = false`). They are never substituted with zero.

## 2. Peer Comparison (`PeerComparisonService`)
- **Fixed (D9):** Duplicate symbols are explicitly rejected before building `valuesBySymbol`.
- **Verified:** Enforces 2–6 companies, emits compatibility warnings on mixed `scope`, `periodType`, `unit`, or `currency`, excludes missing values from median and leader selection, and applies `higherIsBetter` direction correctly.

## 3. Historical Valuation (`HistoricalValuationService`)
- **Fixed (D6):** Added deterministic tie-breaking by `periodEnd` ascending when two filings share the same `effectiveAvailableDate`.
- **Verified formula:** For each `tradeDate`, only filings with `effectiveAvailableDate <= tradeDate` and matching `FinancialScope` are eligible. Zero/negative EPS, book value, and revenue per share yield `null`.
- **Scope:** Supports P/E, P/B, and P/S only; does **not** claim historical EV/EBITDA, EV/EBIT, or FCF yield.

## 4. Financial Quality (`FinancialQualityService`)
- **Fixed (D7):** Replaced `(patGrowth ?? 0) >= 10` with explicit `patGrowth != null && patGrowth >= 10` so missing `patGrowth` never participates in a numeric comparison.
- **Verified:** Five deterministic pillars (`Profitability`, `Growth`, `Balance Sheet`, `Cash Flow`, `Capital Efficiency`) with explicit `evidence`, `missingMetrics`, and `dataCoveragePct`.

## 5. Portfolio Accounting (`PortfolioResearchRepository`)
- **Fixed (D2):**
  - Rejects `SELL` transactions exceeding current held quantity (`StateError`, rolled back atomically inside the SQLite transaction).
  - Rejects negative `fees`, non-finite/non-positive `quantity` or `price`, and invalid ISO `tradeDate` (`ArgumentError`).
- **Verified weighted-average cost formula:**
  - `BUY`: `qty += q`, `invested += (q * p) + fees`
  - `SELL`: `avg = invested / qty`, `qty -= q`, `invested -= avg * q`
  - Full closure (`qty <= 1e-9`) deletes the position row; subsequent `BUY` starts fresh at the new purchase price.
- **Missing EOD price:** `totalMarketValue`, `totalUnrealizedPnl`, and `totalUnrealizedReturnPct` are `null` (incomplete), never zero.
- **Concentration warning:** Triggered when any single position weight reaches `>= 30.0%`.
