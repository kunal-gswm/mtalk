# MoneyTalks — Development Roadmap

## Phase 0: Project Initialization & Audit *(Completed)*
- [x] Inspect workspace and local Flutter/Android toolchain.
- [x] Audit candidate GitHub repositories (`jugaad-data`, `nselib`, `bhavkit`, `bseindia`, `nsepython`, `NseIndiaApi`).
- [x] Document data-source strategy and native Dart adapter decision.
- [x] Initialize Android-only Flutter project with Riverpod, GoRouter, Drift, Dio, WorkManager, `fl_chart`.
- [x] Implement 20-table Drift SQLite schema with FKs, unique constraints, indexes, and migration hooks.
- [x] Implement grey neomorphic theme system, reusable components, 5-tab navigation shell, and placeholder screens.
- [x] Verify formatting, analysis, unit/DB tests, and Android debug APK build.

## Phase 1: Data Ingestion Foundation *(Next Recommended Milestone)*
- Implement `core/network/` (`Dio` client, conservative rate limiter, retry with exponential backoff + jitter).
- Implement `data/adapters/` base contract and SHA-256 response cache.
- Build and test **NSE Bhavcopy** adapter (verify internal trade date against holiday stale-data bug, validate OHLC invariants).
- Build **NSE Index Constituents** adapter for Nifty 500 + major sector indices.
- Implement transaction-safe repositories writing to `instruments`, `daily_prices`, `index_constituents`, and `sync_logs`.
- Add fixture-based unit tests (using real sanitized CSV headers/rows) and manual sync trigger in Settings.

## Phase 2: Market & Sector Analytics Engine
- Compute `stock_metrics`, `sector_metrics`, and `market_metrics` from stored EOD data.
- Add corporate action adjustment logic (keeping raw EOD prices immutable).
- Build **Market** and **Sectors** screens with `fl_chart` visualizations and breadth indicators.

## Phase 3: Discovery & Company Deep-Dive
- Build **Discover** screen (filters by sector, momentum, volume/delivery, RS).
- Build **Company Detail** screen (price history, classification, fundamentals, corporate events).

## Phase 4: News, Events & Background Sync
- Implement public RSS news adapter and entity linking (`news_articles`, `news_entities`).
- Implement corporate announcements adapter (`corporate_events`).
- Wire Android `WorkManager` periodic EOD sync with network/charging constraints and retry logic.

## Phase 5: Saved Research Workspace & Polish
- Complete **Watchlists** and **Research Notes** CRUD workflows.
- Export/backup local SQLite database.
- Performance tuning, offline edge-case QA, and release build verification.
