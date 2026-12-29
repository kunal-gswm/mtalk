# Phase 10.4 — Device Verification (`I2405`, Android 17 / API 37)

- **Device:** `I2405` (`192.168.1.33:33507`, `android-arm64`, Android 17 / API 37).
- **Verified live on device prior to Phase 10.4 (`14316ad`):**
  - `money_talks.sqlite` created cleanly (`389,120` bytes, all 30 Drift v5 tables).
  - Market screen renders cleanly with zero errors (`NO DATA` / `No Synced EOD Data Yet` / `Open Data & Sync`).
  - `androidx.work.workdb` present inside `no_backup/` confirming WorkManager database initialization capability on Android 17.
- **Live WorkManager Doze/periodic firing:** Marked **unverified** (Android scheduling is inexact and requires multi-hour idle observation).
