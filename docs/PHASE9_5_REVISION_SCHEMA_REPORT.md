# Phase 9.5 — Revision Schema Report (`v4 → v5`)

- **Previous:** Drift `v4` (30 tables; `UNIQUE(instrument_id, period_end, period_type, scope, source)`).
- **New:** Drift `v5` (30 tables; `UNIQUE(instrument_id, period_end, period_type, scope, source, revision_identifier)`).
- **Migration method:** Non-destructive SQLite table rebuild inside `onUpgrade (from < 5)` with `PRAGMA foreign_keys = OFF` during copy/swap and `PRAGMA foreign_keys = ON` in `finally`. All existing `id`s, `financial_line_items` FKs, `v4` metadata columns, and indexes (`idx_financial_periods_instrument`, `idx_financial_periods_inst_filing`) are preserved.
