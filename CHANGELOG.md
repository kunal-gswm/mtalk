# Changelog

All notable changes to **MoneyTalks** will be documented in this file.

## [0.9.0] - 2026-12-29 (Phase 8)

### Added
- Replaced Discover, News, and Saved placeholders with functional SQLite-backed screens completing all 5 primary MoneyTalks tabs.
- Added `ScreenerRepository` (query, sector, price, return filters & multi-field sorting) and `WatchlistRepository` (full CRUD + note search).
- Clearly distinguished `EXCHANGE DISCLOSURE` rows from `RSS NEWS` metadata inside the News tab.
- Added `test/phase8_research_experience_test.dart` and updated `test/widget_test.dart`.

## [0.8.2] - 2026-12-29 (Phase 7.2)

### Fixed / Added
- Fixed `NseShareholdingAdapter` to detect real-world `"revisedData": "Revised"` (107 live rows).
- Fixed `NseCorporateActionsAdapter` dividend regex to parse singular `"Re 1 Per Share"` (`RVNL`).
- Validated 15 diverse live NSE shareholding records and 7 live corporate actions.
- Added `test/phase7_2_real_data_validation_test.dart` and Phase 7.2 validation reports.

## [0.8.1] - 2026-12-29 (Phase 7.1)

### Added
- Upgraded Drift database schema from `v1` to `v2` (24 tables total), adding `shareholding_periods`, `shareholding_line_items`, `corporate_action_adjustments`, and `share_capital_history`.
- Added `Phase71Repository` with revision-safe shareholding persistence, idempotency, and `ReconciliationStatus` tracking.
- Added `AdjustedPriceEngine.dividendFactor()` for validated cash-dividend total-return adjustments.
- Added `test/phase7_1_persistence_integrity_test.dart` and Phase 7.1 docs.

## [0.8.0] - 2026-12-29 (Phase 7)

### Added
- Verified live NSE Corporate Actions API and Shareholding Patterns Master API (2,383 rows, HTTP 200).
- Added `NseShareholdingAdapter`, `NseCorporateActionsAdapter`, `AdjustedPriceEngine`, `ShareCapitalSnapshot`, `Phase7ValuationCalculator`, and `Phase7AnomalyDetector`.
- Added `test/phase7_data_intelligence_test.dart` and Phase 7 methodology docs.

## [0.7.0] - 2026-12-29 (Phase 6)

### Added
- Implemented pure-Dart Market Intelligence layer (`IndustryIntelligenceService`, `SectorAttributionService`, `SectorFundamentalsAggregator`, `RotationTransitionAnalyzer`, `MarketResearchObservationService`).
- Added `test/phase6_market_intelligence_test.dart` and Phase 6 methodology docs.

## [0.6.0] - 2026-12-29 (Phase 5)

### Added
- Implemented pure-Dart Company Intelligence services (`CompanyFinancialAnalyzer`, `CompanyValuationEngine`, `CompanyResearchSummaryService`, `CompanyDataQualityService`).
- Added `CompanyIntelligenceRepository` integrating profile, EOD prices, scope-safe XBRL financials, peers, corporate events, linked news, and local `research_notes` CRUD.
- Upgraded `/company/:symbol` to a 9-section grey neomorphic Company Research Workspace with inline Research Notes CRUD.
- Added `test/phase5_company_intelligence_test.dart` and Phase 5 documentation.

## [0.5.3] - 2026-12-29 (Phase 4.3)

### Changed / Added
- Removed hardcoded `OneD` context-ID assumption in `XbrlNormalizer.selectPrimaryDurationContext()` in favor of pure date/duration matching.
- Added `DataHealthEvaluator` (`lib/domain/services/data_health_evaluator.dart`) with strict operational health statuses.
- Verified 3 additional real NSE XBRL filings (`DHARAN`, `SCHAEFFLER`, `HEXT` — 6 real filings cumulative).
- Added `test/phase4_3_runtime_integrity_test.dart` covering DB reopen persistence, corrupt XML cache purge, parse performance, negative PAT/EPS, data health, and stale recovery.
- Added Phase 4.3 audit, coverage, runtime-verification, and implementation reports.

## [0.5.2] - 2026-12-29 (Phase 4.2)

### Added
- Added `xml: ^6.6.1` and implemented modular DOM-based NSE Ind-AS XBRL engine under `lib/data/adapters/xbrl/`.
- Added `XbrlConceptRegistry` covering Income Statement, Balance Sheet, and Cash Flow concepts while keeping unmapped concepts explicitly tracked.
- Verified 3 live NSE Ind-AS XBRL filings (`VSTTILLERS`, `ANSALAPI`, `NITINFIRE`) in `docs/PHASE4_2_REAL_COMPANY_VERIFICATION.md`.
- Added `test/phase4_2_xbrl_test.dart` covering contexts, units, negatives, nils, duplicates, malformed facts, `OneD` vs `FourD`, ratio integration, and Drift idempotency.

## [0.5.1] - 2026-12-29 (Phase 4.1)

### Added
- Verified live NSE Corporate Announcements JSON API (HTTP 200) and NSE Financial Results JSON API (HTTP 200); documented BSE API HTTP 403 block without circumvention.
- Added `NseCorporateAnnouncementsAdapter`, `NseFinancialResultsAdapter`, and `RssNewsAdapter`.
- Added `SyncLogRepository.recoverStaleRunningLogs()` to recover stuck `RUNNING` sync logs after interruption.
- Added `docs/PHASE4_1_GAP_AUDIT.md`, `docs/PHASE4_1_INTEGRATION_REPORT.md`, and `test/phase4_1_integration_test.dart`.

## [0.5.0] - 2026-12-29 (Phase 4)

### Added
- Verified live NSE `ind_close_all_{DDMMYYYY}.csv` official index EOD archive and Economic Times Markets RSS 2.0 feed.
- Added Workstream A: `NseIndexHistoryAdapter`, parser, validator, and idempotent persistence into `instruments` (`INDEX`) + `daily_prices`.
- Added Workstream B: normalized corporate event model, 3-tier deduplication, and `corporate_events` persistence.
- Added Workstream C: normalized financial statement models preserving scope/period/unit, `FundamentalRatiosCalculator`, and `financial_periods` / `financial_line_items` persistence.
- Added Workstream D: dependency-free `RssNewsParser` with CDATA/entity/timestamp handling, URL deduplication, and symbol entity linking.
- Added Workstream E: `EodPipelineOrchestrator` (isolated steps, partial success, source toggles) and `EodSyncScheduler` (`WorkManager` daily periodic sync with network/battery constraints).
- Added Phase 4 unit & integration test suite (`test/phase4_data_expansion_test.dart`) and `docs/PHASE4_DATA_EXPANSION.md`.

## [0.4.0] - 2026-12-29 (Phase 3)

### Added
- Built reusable financial UI components (`MetricValueText`, `StatusPill`, `MetricInfoButton`, `StateMessageCard`, `FinanceFormat`) and `fl_chart` widgets (`EodLineChart`, `VolumeBarChart`, `SectorRotationChart`).
- Added SQLite-backed `IntelligenceRepository` and Riverpod providers for Market Overview, Sector Intelligence, and Sector Detail (Drift schema `v1` unchanged).
- Implemented Market Overview screen with freshness badge, descriptive Market Regime card, compact Major Indices grid, Market Breadth bar + coverage ratio, and Sector Participation card.
- Implemented Sector Intelligence screen with RRG-inspired scatter quadrant plot (`rrg_spread_v1`), sortable leaderboard, and period chips (`1D`–`1Y`).
- Implemented Sector Detail screen (`/sectors/:sectorId`) with explicit methodology badge, historical charts, and sortable constituent leadership table linking to future Company Detail stub (`/company/:symbol`).
- Added widget tests covering loaded, empty, stale, error, rotation, chart, and missing-metric states.

## [0.3.0] - 2026-12-29 (Phase 2)

### Added
- Implemented pure-Dart analytics layer under `lib/domain/analytics/` (`v2.0`):
  - Returns calculator (1/5/21/63/126/252 trading sessions) with corporate-action window flagging.
  - SMA calculator (20/50/100/200) and distance from 52-week high.
  - Relative strength spread calculator (vs Nifty 50 and sector index; not RSI).
  - Volume ratio (zero-volume safe) and delivery % average (null-safe).
  - Market breadth calculator with full `DataCoverage` breakdown and zero-decliner handling.
  - Deterministic RRG-inspired sector rotation classifier (`rrg_spread_v1`).
  - Rule-based descriptive market regime classifier.
- Added batched `AnalyticsRepository` and `AnalyticsOrchestrator` persisting idempotently to `stock_metrics`, `sector_metrics`, and `market_metrics` (Drift schema `v1` unchanged).
- Added independent numerical reference tests (`test/analytics_reference_test.dart`) and Drift integration tests (`test/analytics_integration_test.dart`).
- Added `docs/ANALYTICS_METHODOLOGY.md` and updated architecture, schema, and task docs.

## [0.2.0] - 2026-12-29 (Phase 1)

### Added
- Verified live NSE public archive endpoints (`sec_bhavdata_full`, UDiFF CM ZIP, Nifty 500 + 10 sector constituent CSVs).
- Added reusable `Dio` networking layer (`NetworkConfig`, `RequestPacer`, `RetryPolicy`, `MoneyTalksHttpClient`).
- Added common `MarketDataAdapter<T>` interface, SHA-256 verified `ResponseCache`, CSV/ZIP parsers, and strict validators (including holiday stale-date rejection and OHLC invariants).
- Added `NseBhavcopyAdapter` and `NseIndexConstituentsAdapter` (Nifty 500 + 10 sector indices).
- Added transactional `MarketDataRepository` (with SHA-256 idempotency, safe corrected-file replacement, and versioned `index_constituents`) and `SyncLogRepository`.
- Added `SyncService` orchestration with explicit states and concurrency guard.
- Added minimal `/settings` manual sync screen with Riverpod controller.
- Added sanitized CSV fixtures and comprehensive unit tests (`network_test.dart`, `cache_test.dart`, `parsers_validators_test.dart`, `sync_service_test.dart`).

## [0.1.0] - 2026-12-29 (Phase 0)

### Added
- Completed open-source repository audit in `docs/REPOSITORY_AUDIT.md` covering `jugaad-data`, `nselib`, `bhavkit`, `bseindia`, `nsepython`, and `NseIndiaApi`.
- Defined native Dart EOD data collection strategy and compliance rules in `docs/DATA_SOURCE_STRATEGY.md`.
- Initialized Android-only Flutter project (`com.moneytalks`, `money_talks`) with modular feature-first architecture.
- Added core dependencies: `flutter_riverpod`, `go_router`, `drift`, `sqlite3_flutter_libs`, `path_provider`, `path`, `dio`, `workmanager`, `fl_chart`.
- Implemented Drift SQLite schema v1 with 20 tables, foreign keys, unique constraints, indexes, provenance timestamps, and migration hooks.
- Implemented grey neomorphic design system (`#292A2E` background, `#32343A` elevated, `#25262A` secondary, `#A49AC7` muted violet accent, `#72B99B` positive, `#D98585` negative).
- Implemented GoRouter 5-tab navigation shell (`Market`, `Sectors`, `Discover`, `News`, `Saved`) with reusable neomorphic placeholder screens.
- Added project documentation (`README.md`, `PRODUCT_SPECIFICATION.md`, `SYSTEM_ARCHITECTURE.md`, `DATABASE_SCHEMA.md`, `DEVELOPMENT_ROADMAP.md`, `TASKS.md`).
- Added unit tests for database schema creation, constraints, foreign keys, migrations, and app navigation shell.
