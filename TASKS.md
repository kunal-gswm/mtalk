# MoneyTalks — Tasks

## Phase 0: Initialization & Audit
- [x] Stage A: Inspect workspace and local toolchain (`D:\flutter`, `D:\Android\Sdk`, JDK 21)
- [x] Stage B: Audit GitHub repositories (`docs/REPOSITORY_AUDIT.md`)
- [x] Stage C: Finalize data collection strategy (`docs/DATA_SOURCE_STRATEGY.md`)
- [x] Stage D: Initialize Flutter project, dependencies, and folder structure
- [x] Stage E: Implement 20-table Drift SQLite database foundation and migration hooks
- [x] Stage F: Implement grey neomorphic theme, reusable components, navigation shell, placeholder screens
- [x] Stage G: Run format, analyze, unit tests, DB verification, and Android debug APK build

## Phase 8: Market Intelligence & Professional Research Experience
- [x] Create `docs/PHASE8_INITIAL_AUDIT.md`
- [x] Implement `ScreenerRepository` and functional Discover stock screener (`/discover`)
- [x] Implement functional News & Official Exchange Disclosures feed (`/news`)
- [x] Implement `WatchlistRepository` and functional Saved Watchlists & Research Notes (`/saved`)
- [x] Add `test/phase8_research_experience_test.dart` and update `test/widget_test.dart`
- [x] Create `docs/PHASE8_IMPLEMENTATION_REPORT.md`
- [x] Run format, analyze, full test suite, and debug APK build

## Phase 7.2: Multi-Company Validation & Financial Data Reliability
- [x] Validate 15 real diverse NSE shareholding records (all reconciled to `100.00%`) and fix `"Revised"` flag bug
- [x] Validate all 7 live NSE corporate actions and fix singular `"Re 1"` dividend regex bug
- [x] Add `test/phase7_2_real_data_validation_test.dart` (file-backed SQLite reopen, chained split+bonus, valuation)
- [x] Create Phase 7.2 validation & reconciliation documentation set
- [x] Run format, analyze, full test suite, and debug APK build

## Phase 7.1: Persistence, Historical Integrity & Real-Data Validation
- [x] Upgrade Drift schema cleanly from `v1` to `v2` (24 tables total, non-destructive `onUpgrade`)
- [x] Regenerate `app_database.g.dart` via `build_runner`
- [x] Implement `Phase71Repository` (shareholding revisions, corporate actions, share capital, reconciliation statuses)
- [x] Add `AdjustedPriceEngine.dividendFactor()` for validated total-return adjustment
- [x] Add `test/phase7_1_persistence_integrity_test.dart` and Phase 7.1 documentation set
- [x] Run format, analyze, full test suite, and debug APK build

## Phase 7: Data Intelligence, Ownership & Valuation Infrastructure
- [x] Verify live NSE `corporates-corporateActions` and `corporate-share-holdings-master` APIs (HTTP 200)
- [x] Implement `NseShareholdingAdapter` and `NseCorporateActionsAdapter`
- [x] Implement `AdjustedPriceEngine`, `ShareCapitalSnapshot`, `Phase7ValuationCalculator`, and `Phase7AnomalyDetector`
- [x] Add `test/phase7_data_intelligence_test.dart` and Phase 7 documentation set
- [x] Run format, analyze, full test suite, and debug APK build

## Phase 6: Market Intelligence & Sector Rotation Engine
- [x] Create `docs/PHASE6_MARKET_INTELLIGENCE_AUDIT.md`
- [x] Implement `lib/domain/services/market_intelligence/` (models, industry, attribution, median aggregator, rotation transitions, observations)
- [x] Add `test/phase6_market_intelligence_test.dart`
- [x] Create Phase 6 architecture, regime, rotation, attribution, coverage, and implementation docs
- [x] Run format, analyze, full test suite, and debug APK build

## Phase 5: Company Intelligence & Fundamental Research Engine
- [x] Create `docs/PHASE5_COMPANY_INTELLIGENCE_AUDIT.md`
- [x] Implement pure-Dart engines (`company_intelligence_models`, `company_financial_analyzer`, `company_valuation_engine`, `company_research_summary_service`, `company_data_quality_service`)
- [x] Implement `CompanyIntelligenceRepository` with local `research_notes` CRUD
- [x] Implement Riverpod `companyWorkspaceProvider` and full 9-section `CompanyDetailScreen`
- [x] Add `test/phase5_company_intelligence_test.dart`
- [x] Write Phase 5 architecture, formulas, coverage, and implementation docs
- [x] Run format, analyze, full test suite, and debug APK build

## Phase 4.3: Automated Reliability & Data Integrity
- [x] Remove hardcoded `OneD` context assumption in `XbrlNormalizer` (pure date-based selection)
- [x] Implement `DataHealthEvaluator` (HTTP 200 / 0-record runs never marked healthy)
- [x] Verify additional real NSE XBRL filings (`DHARAN`, `SCHAEFFLER`, `HEXT` — 6 total verified across 4.2–4.3)
- [x] Add `test/phase4_3_runtime_integrity_test.dart` (DB reopen, corrupt XML cache, 400-fact perf, data health, stale recovery)
- [x] Create `PHASE4_3_RUNTIME_AUDIT.md`, `PHASE4_3_XBRL_COVERAGE_REPORT.md`, `PHASE4_3_RUNTIME_VERIFICATION.md`, `PHASE4_3_IMPLEMENTATION_REPORT.md`
- [x] Run format, analyze, full test suite, and debug APK build

## Phase 4.2: XBRL Financial Statement Extraction & Normalization
- [x] Add `xml: ^6.6.1` package (proper DOM XML parsing, no regexes)
- [x] Download and verify 3 real NSE Ind-AS XBRL filings (`VSTTILLERS`, `ANSALAPI`, `NITINFIRE`)
- [x] Implement modular XBRL engine (`xbrl_models`, `xbrl_concept_registry`, `xbrl_parser`, `xbrl_normalizer`, `xbrl_validator`, `xbrl_extractor_adapter`)
- [x] Write docs (`PHASE4_2_XBRL_AUDIT.md`, `XBRL_CONCEPT_MAPPING.md`, `PHASE4_2_REAL_COMPANY_VERIFICATION.md`, `PHASE4_2_IMPLEMENTATION_REPORT.md`)
- [x] Add fixture-based test suite (`test/phase4_2_xbrl_test.dart`)
- [x] Run format, analyze, full test suite, and debug APK build

## Phase 4.1: Data Integration Completion & Runtime Verification
- [x] Produce `docs/PHASE4_1_GAP_AUDIT.md`
- [x] Verify live NSE corporate announcements JSON (HTTP 200), NSE financial results JSON (HTTP 200), BSE API (HTTP 403 blocked), and RSS (HTTP 200)
- [x] Implement `NseCorporateAnnouncementsAdapter`, `NseFinancialResultsAdapter`, and `RssNewsAdapter`
- [x] Implement `SyncLogRepository.recoverStaleRunningLogs()` for interrupted runs
- [x] Add `test/phase4_1_integration_test.dart` covering announcements, filings, RSS, stale recovery, and retry skipping
- [ ] Android `WorkManager` runtime verification (**BLOCKED:** no device/AVD attached)
- [x] Run format, analyze, full test suite, and debug APK build

## Phase 4: Data Intelligence Expansion
- [x] Verify live NSE `ind_close_all` index CSV and Economic Times Markets RSS endpoints (HTTP 200)
- [x] Implement Workstream A: `NseIndexHistoryAdapter`, parser, validator, and `INDEX` persistence
- [x] Implement Workstream B: normalized corporate event model, deduplication, and repository
- [x] Implement Workstream C: financial statement models, unit conversion, ratio calculator, and repository
- [x] Implement Workstream D: RSS 2.0 parser, entity linker, and news repository
- [x] Implement Workstream E: `EodPipelineOrchestrator` and `EodSyncScheduler` (`WorkManager`)
- [x] Add `NSE Official Index History (EOD)` manual sync option to Settings
- [x] Add Phase 4 unit & integration tests (`test/phase4_data_expansion_test.dart`) and docs
- [x] Run format, analyze, full test suite, and debug APK build

## Phase 3: Market & Sector Intelligence UI
- [x] Create reusable financial UI components & `fl_chart` widgets (`EodLineChart`, `VolumeBarChart`, `SectorRotationChart`)
- [x] Create SQLite-backed `IntelligenceRepository` and Riverpod providers
- [x] Implement Market Overview screen (freshness header, regime, major indices, breadth + coverage, participation)
- [x] Implement Sector Intelligence screen (RRG-inspired rotation plot, sortable leaderboard, period chips)
- [x] Implement Sector Detail screen (methodology badge, returns, breadth, historical charts, constituent leadership) & Company Detail stub route
- [x] Add Phase 3 widget tests (`test/phase3_ui_test.dart`) and update `widget_test.dart`
- [x] Run format, analyze, full test suite, and debug APK build

## Phase 2: Market & Sector Analytics Engine
- [x] Inspect Drift v1 schema and confirm zero breaking migration required
- [x] Implement pure-Dart models, coverage tracking, and `AnalyticsDataValidator`
- [x] Implement 7 calculators (returns, SMA, RS, volume/delivery, breadth, RRG rotation, market regime)
- [x] Implement `MarketAnalyticsService`, `SectorAnalyticsService`, and `AnalyticsOrchestrator`
- [x] Implement batched transactional `AnalyticsRepository` (idempotent writes, immutable raw prices)
- [x] Add independent numerical reference tests and Drift integration tests
- [x] Create `docs/ANALYTICS_METHODOLOGY.md` and update architecture/schema/changelog docs
- [x] Run format, analyze, full test suite, and debug APK build

## Phase 1: Data Ingestion Foundation
- [x] Verify live NSE public archive & 11 constituent CSV endpoints (all HTTP 200)
- [x] Build reusable `Dio` network layer (pacing, backoff + jitter, retry policy, cancellation)
- [x] Build adapter contract, SHA-256 verified cache, CSV/ZIP parsers, and strict validators
- [x] Build transactional `MarketDataRepository` and `SyncLogRepository` (no schema change required)
- [x] Build `SyncService` with explicit states and duplicate-run concurrency lock
- [x] Build minimal Settings data-management screen (`/settings`) with manual sync trigger
- [x] Add fixture-based unit tests (network, cache, parsers/validators, sync service/idempotency/versioning)
- [x] Update documentation and verify format, analyze, tests, and debug APK build
