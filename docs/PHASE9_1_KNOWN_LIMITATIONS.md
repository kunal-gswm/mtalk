# Phase 9.1 — Known Limitations

1. **Unpopulated Screener Metrics:** Valuation multiples (`pe`, `pb`, `ps`, `evToEbitda`, `evToEbit`, `dividendYield`, `earningsYield`, `fcfYield`, `marketCap`), CAGR (`revenueCagr3y`, `revenueCagr5y`), `ebitdaGrowth`, `epsGrowth`, and `rsSector` are **not** computed inside `ScreenerRepository.screenAdvanced` yet and remain explicitly `null` rather than synthesized.
2. **Historical Valuation UI Surface:** `HistoricalValuationService` is verified at the unit/service level (point-in-time P/E, P/B, P/S with zero look-ahead bias) but is not yet rendered as a dedicated historical valuation chart inside `CompanyDetailScreen`.
3. **Portfolio Sell Fees & Same-Date Ordering:** `BUY` fees are included in cost basis (`invested += qty * price + fees`). `SELL` fees are validated (`>= 0`) and stored on `portfolio_transactions`, but realized P&L / net proceeds reporting is not yet exposed. Same-date transactions order deterministically by `id ASC`.
4. **Saved Thesis Creation UI:** `SavedScreen` now displays persisted investment theses from `InvestmentThesisRepository`, including status and update counts, while full in-app thesis editing/status-change dialogs remain a follow-up UI convenience.
5. **Android Device Runtime:** Background WorkManager execution, process-death persistence, and live device UI rendering remain **unverified** because no Android device or AVD is attached.
6. **Peer Comparison Selector Scale:** `PeerComparisonScreen` currently renders chips for up to 30 stored equities (`.take(30)`).
