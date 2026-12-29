# Phase 9.3 — Known Limitations

1. **Missing `filingDate` on `financial_periods` (Schema `v3`):** Until a future migration adds `filingDate` to `financial_periods` and backfills verified filing dates from NSE announcements/results metadata, `_HistoricalValuationCard` honestly reports historical point-in-time valuation as unavailable rather than substituting `periodEnd`.
2. **Historical P/B & P/S Inputs:** Require historical point-in-time share counts and verified filing dates; current share counts are never retroactively applied.
3. **Unpopulated Screener Metrics:** `revenueCagr3y`, `revenueCagr5y`, `dividendYield`, `evToEbit`, and `rsSector` remain explicitly `null`.
4. **N+1 Reads in `ScreenerRepository.screenAdvanced`:** Acceptable for personal local SQLite use; candidate for batched SQL joins if universe scales significantly.
5. **Android Device Runtime & Live Reconciliation:** No physical Android device or emulator is attached; WorkManager background execution and on-device rendering remain **unverified**. Fixture tests verify logic and SQLite behavior, not live exchange accuracy beyond previously captured Phase 4.2/7.2 real-source validations.
