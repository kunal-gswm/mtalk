# MoneyTalks — Phase 4: Data Intelligence Expansion

**Date:** 2026-12-29  
**Schema Version:** Drift `v1` (reused without breaking migrations)

---

## 1. Verified Live Endpoints

| Workstream | Endpoint | Status (2026-12-29) | Format / Notes |
| --- | --- | --- | --- |
| **A. Official NSE Index History** | `https://nsearchives.nseindia.com/content/indices/ind_close_all_{DDMMYYYY}.csv` | HTTP 200 (`text/csv`, 13.8 KB) | `Index Name,Index Date,Open Index Value,High Index Value,Low Index Value,Closing Index Value,Points Change,Change(%),Volume,Turnover (Rs. Cr.),P/E,P/B,Div Yield`. Date format `DD-MM-YYYY`; turnover converted from Rs. Cr. (`* 1e7`). Includes all 12 target indices in one file. |
| **D. Public Markets RSS** | `https://economictimes.indiatimes.com/markets/rssfeeds/1977021501.cms` | HTTP 200 (`text/xml`, 49.7 KB) | Standard RSS 2.0 XML with `<title>`, `<description>`, `<link>`, `<pubDate>` (RFC 2822). Metadata & links only. |

---

## 2. Implemented Workstreams

- **Workstream A (`nse_index_history_*`):** Parser, validator (OHLC invariants, stale-date guard, canonical symbol mapping including `NIFTY FINANCIAL SERVICES` → `NIFTY FIN SERVICE`), adapter with SHA-256 caching, and idempotent persistence into `instruments` (`INDEX`) + `daily_prices`.
- **Workstream B (`corporate_event_model.dart`):** Normalized event categories (`EARNINGS`, `BOARD_MEETING`, `DIVIDEND`, `BONUS`, `SPLIT`, `RIGHTS`, `MNA`, `SHAREHOLDING`, `ORDER_WIN`, `FILING`), deterministic 3-tier deduplication (`sourceId` → `sourceUrl` → normalized fallback), and safe `corporate_events` persistence without auto-confirming `corporate_actions` from headlines.
- **Workstream C (`financial_statement_model.dart`):** Explicit `FinancialScope` (`STANDALONE` / `CONSOLIDATED`), `FinancialPeriodType` (`Q1`–`Q4`, `H1`, `FY`, `TTM`), `FinancialUnitScale` (`ACTUAL`, `LAKH`, `CRORE` with explicit conversion), `FundamentalRatiosCalculator` (YoY/QoQ growth, margins, D/E, ROE, ROCE with null/negative-base guards), and idempotent persistence to `financial_periods` + `financial_line_items`.
- **Workstream D (`rss_news_parser.dart`):** Dependency-free RSS 2.0 XML parser handling CDATA, HTML stripping, entity decoding, RFC-2822/ISO timestamps, malformed feed rejection, URL deduplication, and regex symbol entity linking into `news_articles` + `news_entities`.
- **Workstream E (`eod_pipeline_orchestrator.dart`, `eod_sync_scheduler.dart`):** Multi-step isolated EOD pipeline supporting partial success, per-source enable/disable toggles persisted in `app_metadata`, `skipAlreadySucceeded` retry optimization, concurrency lock, and Android `WorkManager` daily periodic scheduling with network & battery constraints.
- **Settings (`settings_controller.dart`):** Added `NSE Official Index History (EOD)` manual sync option alongside Bhavcopy, Nifty 500, and Sector Indices.

---

## 3. Limitations & Next Steps

- Live NSE/BSE corporate-announcement JSON APIs and official company XBRL/PDF filing parsers are intentionally left as adapter plugs behind the normalized Phase 4 models & repositories rather than scraping brittle endpoints with cookies/anti-bot walls.
- `WorkManager` does not guarantee exact wall-clock execution on Android; manual sync remains available.
- No Drift schema migration was required (`v1` already contains all target tables).
