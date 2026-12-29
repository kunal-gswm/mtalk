# MoneyTalks — Phase 7 Data Quality Methodology

`Phase7AnomalyDetector` emits non-destructive warnings for ownership-total mismatches (`OWNERSHIP_TOTAL_MISMATCH`), non-positive share counts (`INVALID_SHARE_COUNT`), and unexplained share-count jumps >25% (`UNEXPLAINED_SHARE_COUNT_JUMP`). Raw data is never silently mutated.
