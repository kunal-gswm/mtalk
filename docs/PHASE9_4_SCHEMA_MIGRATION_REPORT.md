# Phase 9.4 — Schema Migration Report (`v3 → v4`)

- **Previous version:** Drift `v3` (30 tables)
- **New version:** Drift `v4` (30 tables — zero new tables added)
- **Non-destructive migration:** `m.addColumn(...)` on `financial_periods` for:
  - `filingDate` (`TEXT NULL`)
  - `publicationTimestamp` (`TEXT NULL`)
  - `sourceAnnouncementId` (`TEXT NULL`)
  - `sourceUrl` (`TEXT NULL`)
  - `revisionIdentifier` (`TEXT NOT NULL DEFAULT '1'`)
  - `availabilityDateConfidence` (`TEXT NOT NULL DEFAULT 'UNKNOWN'`)
- **New index:** `idx_financial_periods_inst_filing (instrument_id, filing_date)`.
- **Legacy row preservation:** All pre-existing `v3` rows retain `filingDate = NULL` and `availabilityDateConfidence = 'UNKNOWN'` (verified by `test/phase9_4_provenance_test.dart`).
