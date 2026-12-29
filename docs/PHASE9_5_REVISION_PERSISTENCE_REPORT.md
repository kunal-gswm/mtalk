# Phase 9.5 — Revision Persistence Report

- Multiple revisions of the same `(instrument, periodEnd, periodType, scope, source)` now coexist cleanly in SQLite without overwriting original observations.
- Duplicate insertion of the same `revisionIdentifier` is rejected by SQLite's `UNIQUE` constraint (verified in `test/phase9_5_revision_persistence_test.dart`).
- `financial_line_items` remain bound to the exact `period_id` of their revision.
- `PointInTimeFinancialService.selectFilingWithDiagnostics` strictly orders by `(periodEnd, effectiveAvailableDate, publicationTimestamp)` and never relies on lexicographic `revisionIdentifier` ordering. Same-timestamp ties expose `hasAmbiguousTie = true`.
