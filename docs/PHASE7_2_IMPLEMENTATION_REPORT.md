# MoneyTalks — Phase 7.2 Implementation Report

**Date:** 2026-12-29  
**Schema Version:** Drift `v2` (unchanged from 7.1)

- **2 real-world parsing bugs caught & fixed** via live NSE validation:
  1. `NseShareholdingAdapter`: `"revisedData": "Revised"` (107 live rows!) in addition to `"Y"`.
  2. `NseCorporateActionsAdapter`: singular `"Re 1 Per Share"` dividend phrasing (`RVNL`).
- Validated **15 diverse real shareholding records** (all reconciled to `100.00%`) and **all 7 live corporate actions**.
- Added `test/phase7_2_real_data_validation_test.dart` covering multi-company file-backed SQLite persistence/reopen, chained split+bonus independent reconciliation, `"Re 1"` dividend parsing, and share-capital/market-cap reconciliation.
