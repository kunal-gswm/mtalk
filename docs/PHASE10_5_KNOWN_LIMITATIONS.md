# Phase 10.5 — Known Limitations

1. **Multi-Hour Doze & Periodic WorkManager Firing:** Background callback execution is implemented and compiles cleanly, but multi-hour Android Doze/battery-optimization scheduling remains **unverified** on physical hardware (Android WorkManager scheduling is inexact).
2. **Bulk XBRL XML Download in Settings:** `SyncSourceOption.financialResults` fetches filing metadata and filters out placeholder `/-` URLs; downloading all 3,798 individual XML files in a single mobile tap is intentionally deferred to keep bandwidth and pacing conservative.
