# MoneyTalks — Phase 7.1 Data Reconciliation

Explicit `ReconciliationStatus` values persisted on observations:
- `VERIFIED`
- `RECONCILIATION_REQUIRED`
- `STALE`
- `INCOMPLETE`
- `SOURCE_CONFLICT`
- `UNAVAILABLE`

Ownership filings whose totals deviate from `100%` by more than `±0.5 pp` are persisted with `RECONCILIATION_REQUIRED` rather than silently altered.
