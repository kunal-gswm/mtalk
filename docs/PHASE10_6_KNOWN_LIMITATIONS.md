# Phase 10.6 — Known Limitations

1. **Batch Size Cap:** Default foreground batch size is capped at 5 filings per tap to respect mobile bandwidth and NSE pacing.
2. **Device Walkthrough Pending:** `I2405` wireless debugging disconnected before Phase 10.6 verification.
3. **Resumable Cursor Persistence:** `XbrlBatchReport.remainingCount` exposes remaining filings; persisting an automatic resume cursor across app restarts can use `app_metadata` in a follow-up.
