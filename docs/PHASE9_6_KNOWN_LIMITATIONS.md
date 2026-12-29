# Phase 9.6 — Known Limitations

1. **Performance of Live XML Downloads:** 12 live NSE XBRL documents (19 KB – 63 KB each) downloaded in `47 ms – 709 ms` each; bulk Nifty 500 backfills should keep conservative request pacing.
2. **Consolidated Reconciliation Differences:** `PBT - Tax == PAT` does not hold strictly when share of profit/loss of associates, discontinued operations, or non-controlling interest are present.
3. **Android Device Runtime:** No physical device or AVD attached; on-device execution remains unverified.
