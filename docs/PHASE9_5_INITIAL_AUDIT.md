# Phase 9.5 — Initial Audit

**Date:** 2026-12-29  
**Baseline:** Phase 9.4 complete, Drift schema `v4` (30 tables), `flutter analyze` 0 issues, `flutter test` 112/112 passed.

## Critical Defects Confirmed
1. **`FinancialPeriods` Unique Constraint Blocks Coexisting Revisions:**
   - Current unique key: `{instrumentId, periodEnd, periodType, scope, source}`.
   - Missing `revisionIdentifier` means inserting a revised filing (`revisionIdentifier = '2'` or `'R1'`) for the same `(instrumentId, periodEnd, periodType, scope, source)` fails with a `UNIQUE` constraint error or overwrites the original row.
   - **Fix:** Drift `v4 → v5` non-destructive table rebuild changing the unique key to `{instrumentId, periodEnd, periodType, scope, source, revisionIdentifier}`, preserving all existing `id`s, `financial_line_items` FK links, filing metadata, and indexes.
2. **Lexicographic Revision Ordering Risk in `PointInTimeFinancialService`:**
   - Comparing `'2'.compareTo('10')` sorts `'10'` **before** `'2'`.
   - **Fix:** Primary temporal sort remains `(periodEnd ASC, effectiveAvailableDate ASC, publicationTimestamp ASC)`. Same-date ambiguity is exposed via `hasAmbiguousTie` / `selectFilingWithDiagnostics` rather than inventing lexicographic order.
