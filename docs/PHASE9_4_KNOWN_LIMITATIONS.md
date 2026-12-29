# Phase 9.4 — Known Limitations

1. **Live 10-Company Reconciliation:** Deferred (no live NSE requests executed in Phase 9.4). Prior real-source verifications remain documented in Phases 4.2 and 7.2.
2. **Historical P/B & P/S:** Mathematically supported in `HistoricalValuationService` when historical per-share values and verified availability dates exist; not auto-populated without verified historical share counts.
3. **Android Device Runtime:** No physical Android device or emulator attached; WorkManager execution and on-device rendering remain unverified.
4. **Unique Key on `financial_periods`:** Still `(instrumentId, periodEnd, periodType, scope, source)`. Storing two separate revisions of the same `(periodEnd, periodType, scope, source)` simultaneously in SQLite would require adding `revisionIdentifier` to the unique key in a future migration.
