# Phase 9.6 — Revision Ingestion Report

- **`ACC` Q3 FY25 Consolidated** provides textbook real-world proof of why Drift `v5` revision-safe persistence is mandatory:
  - Original `1190839` (`2025-01-28T11:50:47`): `REVENUE = ₹5,207.29 Cr`.
  - Revised `1191885` (`2025-01-31T18:45:17`): `REVENUE = ₹5,927.38 Cr` (**+₹720.09 Cr / +13.83%**).
- Verified in `test/phase9_6_xbrl_reconciliation_test.dart`: both revisions persist as separate `financial_periods` rows with distinct `financial_line_items` in file-backed SQLite; `PointInTimeFinancialService` returns `5207.29` on `2025-01-29` and `5927.38` on `2025-02-01`.
- **`ADANIENSOL` Q3 FY25 Consolidated** (`1190421` vs `1192459`): both returned identical headline P&L numbers (`54,331` bytes each), confirming a newer `seqNumber` may be a footnote/non-headline re-filing.
