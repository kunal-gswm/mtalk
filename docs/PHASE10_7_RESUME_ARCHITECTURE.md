# Phase 10.7 — Resume Architecture

- Stored under `app_metadata` key `xbrl_batch_resume_cursor` (zero new database tables; Drift remains `v5`, 30 tables).
- Tracks `jobId`, `selectionKey`, `status` (`IDLE`, `RUNNING`, `PAUSED`, `COMPLETED`, `PARTIAL`, `FAILED`, `CANCELLED`), `lastSuccessfulSeq`, `completedSeqs`, `failedSeqs`, `totalEligible`, counts, and `updatedAt`.
- **Advancement rule:** `completedSeqs` and `lastSuccessfulSeq` advance **only** after successful database persistence or deliberate terminal skip of placeholder `/-` URLs.
- **Corruption safety:** Invalid JSON or mismatched `selectionKey` returns `null` without touching `financial_periods` or `financial_line_items`.
