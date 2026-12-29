# Phase 10.4 — Initial Audit

**Date:** 2026-12-29  
**Baseline commit:** `14316ad` (`sqlite3_flutter_libs 0.5.42` + `INTERNET`/`ACCESS_NETWORK_STATE` permissions verified on `I2405`, Android 17 / API 37).

## P1 Gaps Confirmed
1. **WorkManager missing startup initialization:** `EodSyncScheduler.scheduleDailyEodSync()` existed, but `Workmanager().initialize(...)` and `@pragma('vm:entry-point')` callback dispatcher were never registered in `main.dart`.
2. **Incomplete Settings sources & missing Sync All:** `SyncSourceOption` exposed only 4 of 9 sources (missing Corporate Announcements, Financial Results / XBRL, Shareholding, Corporate Actions, RSS News) and had no sequential **Sync All** queue.
3. **Raw `error.toString()` across 9 files:** `company_detail_screen.dart`, `peer_comparison_screen.dart`, `discover_screen.dart`, `news_screen.dart`, `sector_detail_screen.dart`, `sectors_screen.dart`, `portfolio_research_screen.dart`, `saved_screen.dart`, `settings_controller.dart`.
4. **No HTTP 404 trading-day fallback:** `_defaultSyncDate()` selected today's weekday even on NSE holidays or before EOD publication without stepping back on 404.
