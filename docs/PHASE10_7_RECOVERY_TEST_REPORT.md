# Phase 10.7 — Recovery Test Report

Verified in `test/phase10_7_recovery_test.dart` on file-backed SQLite:
- Run 1 processes batch of 2 (`1190839` succeeds, `FAIL_TEMP` fails, `1191885` pending); cursor persists `status = PAUSED`, `lastSuccessfulSeq = '1190839'`.
- Database closed and reopened (simulating process termination).
- Run 2 skips `1190839` (never redownloaded), retries `FAIL_TEMP`, processes `1191885`, transitions cursor to `COMPLETED`, and preserves all 3 distinct `financial_periods` rows.
- Corrupted JSON in `app_metadata` safely returns `null` without affecting any persisted financial rows.
