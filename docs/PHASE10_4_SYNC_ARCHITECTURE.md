# Phase 10.4 — Sync Architecture

- **Background scheduling:** `EodSyncScheduler.initializeAndSchedule()` in `lib/domain/services/eod_sync_scheduler.dart` registers top-level `@pragma('vm:entry-point') moneyTalksCallbackDispatcher` once at startup via `main.dart` (`unawaited` so first frame is never blocked).
- **Manual sources (all 9):** `nseBhavcopy`, `nseIndexHistory`, `nifty500`, `sectorConstituents`, `corporateAnnouncements`, `financialResults`, `shareholding`, `corporateActions`, `rssNews`.
- **Sequential Sync All queue:** Executes all 9 sources sequentially with independent failure handling, preventing duplicate concurrent runs via `state.isSyncing`.
- **Trading-day fallback:** `TradingDayFallback` steps back to previous weekdays **only** on HTTP `404` (never `403`/`429`/`5xx`/timeouts).
