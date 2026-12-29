# Phase 10.6 — XBRL Validation Report

- Verified placeholder URLs ending in `/-` are cleanly skipped before any HTTP download.
- Verified `LevelOfRoundingUsedInFinancialStatements` distinction documented in Phase 9.6 remains intact.
- Verified `SUCCESS` vs `PARTIAL` (when `unmappedConcepts.isNotEmpty`) vs `FAILED` vs `SKIPPED` outcomes.
