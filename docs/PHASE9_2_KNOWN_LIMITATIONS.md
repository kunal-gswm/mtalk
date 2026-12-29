# Phase 9.2 — Known Limitations

1. **Screener Metrics Explicitly Left `null`:** `revenueCagr3y`, `revenueCagr5y`, `dividendYield`, `evToEbit`, and `rsSector` remain `null` because persisted multi-year annual series, aggregated annual cash dividends, and sector-index RS are not uniformly available.
2. **Historical P/B and P/S in Company UI:** `_HistoricalValuationCard` renders point-in-time P/E when non-quarterly EPS filings exist; historical per-share book value and revenue inputs are required before displaying historical P/B and P/S bands.
3. **Filing Date Fallback:** In `_HistoricalValuationCard`, `effectiveAvailableDate` uses `periodEnd` when a separate filing date is not stored on `financial_periods`.
4. **Android Device Runtime:** No physical device or emulator is attached; WorkManager execution and on-device rendering remain unverified.
