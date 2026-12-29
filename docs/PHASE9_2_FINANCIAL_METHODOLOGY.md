# Phase 9.2 — Financial Methodology

## 1. Advanced Screener Valuation & Growth Metrics
- **Market Cap (Cr):** `latestClose × shareCapitalHistory.outstandingShares` (only when `outstandingShares` is explicitly reported; issued shares are **never** silently substituted).
- **P/E, P/B, P/S, EV/EBITDA, Earnings Yield:** Reused directly from `CompanyValuationEngine` (single-quarter periods do not silently annualize `P/E`, `P/S`, `EV/EBITDA`, or `Earnings Yield`).
- **FCF Yield %:** `(freeCashFlow / marketCapCrore) × 100` (non-quarterly periods with `marketCapCrore > 0`).
- **EBITDA Growth % & EPS Growth %:** Computed across two comparable `(scope, periodType, unit, currency)` periods only when previous value is strictly positive.
- **Left explicitly `null`:** `revenueCagr3y`, `revenueCagr5y`, `dividendYield`, `evToEbit`, `rsSector`.

## 2. Historical Valuation (Point-in-Time)
- Integrated into `CompanyDetailScreen` via `HistoricalValuationService`.
- Enforces `effectiveAvailableDate <= tradeDate` strictly (zero look-ahead bias).
- Uses non-quarterly EPS periods only; unavailable observations are never interpolated or plotted as zero.

## 3. Portfolio Realized P&L & Fee Accounting
- `BUY`: `invested += (quantity × price) + fees`
- `SELL`: `costBasisSold = avgCost × sellQty`; `grossProceeds = sellQty × sellPrice`; `netProceeds = grossProceeds - sellFees`; `realizedPnl += netProceeds - costBasisSold`; `invested -= costBasisSold`
- `totalFees`: cumulative `BUY` + `SELL` fees.
- `totalReturn`: `realizedPnl + totalUnrealizedPnl` (only when all open positions have valid EOD prices; no double-counting).
