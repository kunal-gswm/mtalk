# MoneyTalks — Phase 4.1 Gap Audit

**Audit Date:** 2026-12-29  
**Purpose:** Honestly separate what is implemented, modelled, fixture-tested, live-verified, and blocked.

| Component | Phase 4 Status | Live Source Verification (2026-12-29) | Android Runtime Verification | Gap / Action in Phase 4.1 |
| --- | --- | --- | --- | --- |
| NSE Equity Bhavcopy (`sec_bhavdata_full`) | Implemented + fixture-tested | **Verified (HTTP 200)** | Not verified (no device/AVD) | Keep as-is |
| NSE UDiFF Bhavcopy ZIP | Implemented + fixture-tested | **Verified (HTTP 200)** | Not verified (no device/AVD) | Keep as-is |
| NSE Index Constituents (11 CSVs) | Implemented + fixture-tested | **Verified (HTTP 200)** | Not verified (no device/AVD) | Keep as-is |
| NSE Official Index History (`ind_close_all`) | Implemented + fixture-tested | **Verified (HTTP 200)** | Not verified (no device/AVD) | Keep as-is |
| NSE Corporate Announcements | Model/repo only in Phase 4 | **Verified (HTTP 200 JSON, no cookie)** | Not verified | **Implement real adapter + parser in Phase 4.1** |
| BSE Corporate Announcements | Not implemented | **BLOCKED (HTTP 403 Forbidden)** | N/A | **Document as blocked; leave disabled (no bypass)** |
| NSE Financial Results Filings | Model/repo only in Phase 4 | **Verified (HTTP 200 JSON, 2.9 MB, no cookie)** | Not verified | **Implement real metadata adapter + parser in Phase 4.1** |
| Economic Times Markets RSS | Parser only in Phase 4 | **Verified (HTTP 200 XML)** | Not verified | **Implement real HTTP RSS adapter in Phase 4.1** |
| Stale `RUNNING` sync log recovery | Missing in Phase 4 | N/A | N/A | **Implement `recoverStaleRunningLogs()` in `SyncLogRepository`** |
| Android `WorkManager` scheduling | Scheduler class exists | N/A | **BLOCKED (no Android device or AVD attached)** | Document clearly as blocked pending device/AVD |
