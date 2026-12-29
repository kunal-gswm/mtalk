# MoneyTalks — Phase 7.1 Implementation Report

**Date:** 2026-12-29  
**Schema Version:** Drift **`v2`** (upgraded non-destructively from `v1`; 24 tables total)

- Added `lib/core/database/tables/phase7_tables.dart` (`shareholding_periods`, `shareholding_line_items`, `corporate_action_adjustments`, `share_capital_history`).
- Updated `AppDatabase` to `schemaVersion => 2` with explicit `onUpgrade` migration and regenerated `app_database.g.dart` via `build_runner`.
- Added `Phase71Repository` (`lib/data/repositories/phase71_repository.dart`) with revision-safe shareholding persistence, idempotent corporate-action persistence, and derived share-capital tracking.
- Added `AdjustedPriceEngine.dividendFactor()` for validated cash-dividend total-return adjustments.
- Added `test/phase7_1_persistence_integrity_test.dart` and updated `test/database_test.dart`.
