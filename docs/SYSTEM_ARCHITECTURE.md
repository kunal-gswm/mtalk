# MoneyTalks — System Architecture

**Version:** 0.1.0 (Phase 0)  
**Pattern:** Modular Feature-First Clean Architecture (UI / Domain / Data / Core)

---

## 1. High-Level Layers

```text
+-------------------------------------------------------+
|                   Presentation Layer                  |
|  features/ (market, sectors, discovery, company,      |
|             news, watchlist, research, settings)      |
|  shared/   (widgets, components)                      |
|  State: Riverpod  |  Routing: GoRouter                |
+-------------------------------------------------------+
                           |
                           v
+-------------------------------------------------------+
|                     Domain Layer                      |
|  domain/entities/      Pure business models           |
|  domain/repositories/  Abstract repository contracts  |
|  domain/services/      Sync & orchestration services  |
|  domain/analytics/     Breadth, RS, metrics engines   |
+-------------------------------------------------------+
                           |
                           v
+-------------------------------------------------------+
|                      Data Layer                       |
|  data/adapters/        Common source adapter contract |
|  data/datasources/     Local (Drift) & remote (Dio)   |
|  data/models/          DTOs, CSV/RSS mappers          |
|  data/repositories/    Repository implementations     |
+-------------------------------------------------------+
                           |
                           v
+-------------------------------------------------------+
|                      Core Layer                       |
|  core/config/          App & sync configuration       |
|  core/database/        Drift DB, tables, migrations   |
|  core/network/         Dio client, pacing, retry      |
|  core/errors/          Typed failure hierarchy        |
|  core/theme/           Neomorphic theme & tokens      |
|  core/utils/           Date, hash, validation utils   |
+-------------------------------------------------------+
```

---

## 2. Folder Structure

```text
lib/
├── main.dart
├── app.dart
├── core/
│   ├── config/
│   ├── database/
│   │   ├── tables/
│   │   ├── app_database.dart
│   │   └── app_database.g.dart
│   ├── errors/
│   ├── network/
│   ├── theme/
│   └── utils/
├── data/
│   ├── adapters/
│   ├── datasources/
│   ├── models/
│   └── repositories/
├── domain/
│   ├── analytics/
│   ├── entities/
│   ├── repositories/
│   └── services/
├── features/
│   ├── company/
│   ├── discovery/
│   ├── market/
│   ├── news/
│   ├── research/
│   ├── sectors/
│   ├── settings/
│   └── watchlist/
└── shared/
    ├── components/
    └── widgets/
```

---

## 3. Key Technical Choices

| Concern | Choice | Rationale |
| --- | --- | --- |
| State management | `flutter_riverpod` | Compile-safe, testable, minimal boilerplate, clean DI for DB/network/repos. |
| Navigation | `go_router` | Declarative routing with `StatefulShellRoute.indexedStack` for preserving tab state across 5 nav tabs. |
| Persistence | `drift` + SQLite | Type-safe schema, explicit FKs/indexes/constraints, clean migration API, `NativeDatabase.memory()` for unit tests. |
| HTTP | `dio` | Interceptors for rate pacing, user-agent headers, timeouts, and exponential backoff retry. |
| Background sync | `workmanager` | Android-native scheduled work with network/battery constraints. |
| Charts | `fl_chart` | Mature Flutter charting library for EOD lines, bars, and sparklines. |

---

## 4. Data Integrity & Offline Principles

1. UI reads exclusively from **local SQLite via Drift** (single source of truth).
2. Network adapters write only through validated, **transaction-safe** repository methods.
3. Every external write logs start/end status, row counts, source, and error details to `sync_logs`.
4. Failed or malformed downloads never overwrite previously valid EOD rows.
5. Foreign key constraints (`PRAGMA foreign_keys = ON`) are enforced on every database connection.

---

## 5. Phase 1 Ingestion Components

- **Network (`lib/core/network/`):** `NetworkConfig`, `RequestPacer`, `RetryPolicy` (retries only timeouts, connection errors, HTTP 429/5xx; never permanent 4xx), `MoneyTalksHttpClient` wrapping `Dio` with cancellation and safe logging.
- **Adapters (`lib/data/adapters/`):** `MarketDataAdapter<T>` contract, `ResponseCache` (atomic SHA-256 verified disk cache), `NseBhavcopyParser` (`sec_bhavdata_full` CSV + UDiFF ZIP), `NseConstituentsParser`, `BhavcopyValidator`, `ConstituentsValidator`, `NseBhavcopyAdapter`, `NseIndexConstituentsAdapter`.
- **Repositories (`lib/data/repositories/`):** `MarketDataRepository` (transactional upserts, SHA-256 replay/replacement policy, versioned `index_constituents` preserving `effective_to`), `SyncLogRepository`.
- **Orchestration (`lib/domain/services/`):** `SyncService` with explicit lifecycle states (`PENDING`, `RUNNING`, `SUCCESS`, `PARTIAL_SUCCESS`, `FAILED`, `SKIPPED`) and per-`(source, date)` concurrency lock.
- **Manual Trigger UI (`lib/features/settings/`):** Minimal `SettingsScreen` (`/settings`) exposing source selector, manual sync button, status, last successful sync, imported/rejected counts, and latest error.

---

## 6. Phase 2 Analytics Engine

- **Models & Validator (`lib/domain/analytics/models/`, `validators/`):** Pure-Dart result envelopes, `DataCoverage`, `PriceObservation`, `AnalyticsDataValidator` (chronological sorting, duplicate/invalid filtering, corporate-action window detection).
- **Calculators (`lib/domain/analytics/calculators/`):** `ReturnsCalculator`, `MovingAverageCalculator`, `RelativeStrengthCalculator`, `VolumeCalculator`, `BreadthCalculator`, `SectorRotationCalculator` (`rrg_spread_v1`), `MarketRegimeCalculator`.
- **Services & Orchestrator (`lib/domain/analytics/services/`):** `MarketAnalyticsService`, `SectorAnalyticsService`, `AnalyticsOrchestrator`.
- **Persistence (`lib/data/repositories/analytics_repository.dart`):** Batched historical reads (zero N+1 loops) and idempotent transactional writes to `stock_metrics`, `sector_metrics`, and `market_metrics` without modifying raw `daily_prices`.

---

## 7. Phase 3 Market & Sector UI

- **Read Layer (`lib/data/repositories/intelligence_repository.dart`):** Reads stored EOD data from SQLite and invokes existing `MarketAnalyticsService` / `SectorAnalyticsService` inside Riverpod `FutureProvider`s (never inside widget `build()` methods).
- **Reusable Components (`lib/shared/components/`):** `financial_ui_components.dart` and `financial_charts.dart` (`fl_chart`).
- **Implemented Screens:** `MarketScreen` (`/market`), `SectorsScreen` (`/sectors` + `SectorRotationChart`), `SectorDetailScreen` (`/sectors/:sectorId`), and `CompanyDetailScreen` stub (`/company/:symbol`).
