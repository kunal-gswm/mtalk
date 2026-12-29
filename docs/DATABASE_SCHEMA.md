# MoneyTalks — Database Schema Reference

**Engine:** SQLite via Drift  
**Schema Version:** `1` (Phase 0 initial foundation)  
**Foreign Keys:** Enforced (`PRAGMA foreign_keys = ON`)  
**Seed Policy:** Schema only — **no fabricated market data** is inserted.

---

## 1. Table Overview (20 Tables)

### Master & Classification

| Table | Purpose | Key Constraints / Indexes |
| --- | --- | --- |
| `instruments` | Listed equities, indices, ETFs (NSE/BSE) | PK `id`; UNIQUE `(exchange, symbol, series)`; index on `isin`, `instrument_type` |
| `sectors` | Macro/broad market sectors | PK `id`; UNIQUE `name`; UNIQUE `code` |
| `industries` | Industries linked to sectors | PK `id`; FK `sector_id -> sectors.id`; UNIQUE `(sector_id, name)` |
| `instrument_classifications` | Versioned mapping of instrument -> sector/industry | PK `id`; FK `instrument_id`, `sector_id`, `industry_id`; UNIQUE `(instrument_id, source, effective_from)` |
| `index_constituents` | Versioned membership & weight in indices (e.g., Nifty 500) | PK `id`; FK `index_instrument_id`, `constituent_instrument_id`; UNIQUE `(index_instrument_id, constituent_instrument_id, effective_from)` |

### Market Data (EOD) & Corporate Actions

| Table | Purpose | Key Constraints / Indexes |
| --- | --- | --- |
| `daily_prices` | Raw EOD OHLCV, turnover, trades, delivery | PK `id`; FK `instrument_id`; UNIQUE `(instrument_id, trade_date, source)`; index on `trade_date` |
| `corporate_actions` | Splits, bonuses, dividends, rights, mergers | PK `id`; FK `instrument_id`; index on `(instrument_id, ex_date)` |

### Computed Analytics & Metrics

| Table | Purpose | Key Constraints / Indexes |
| --- | --- | --- |
| `stock_metrics` | Daily derived stock metrics (returns, RS, DMA, volume ratio) | PK `id`; FK `instrument_id`; UNIQUE `(instrument_id, as_of_date, metric_version)` |
| `sector_metrics` | Daily derived sector breadth, momentum, RS | PK `id`; FK `sector_id`; UNIQUE `(sector_id, as_of_date, metric_version)` |
| `market_metrics` | Daily market-wide breadth, advance/decline, regime | PK `id`; UNIQUE `(market_scope, as_of_date, metric_version)` |

### Financial Statements

| Table | Purpose | Key Constraints / Indexes |
| --- | --- | --- |
| `financial_periods` | Reporting periods (FY/Q, standalone/consolidated, unit, currency) | PK `id`; FK `instrument_id`; UNIQUE `(instrument_id, period_end, period_type, scope, source)` |
| `financial_line_items` | Explicit line items per period with unit & currency metadata | PK `id`; FK `period_id`; UNIQUE `(period_id, statement_type, line_code)` |

### News & Events

| Table | Purpose | Key Constraints / Indexes |
| --- | --- | --- |
| `news_articles` | RSS metadata, headline, URL, summary, publisher | PK `id`; UNIQUE `url`; index on `published_at` |
| `news_entities` | Many-to-many links between news and instruments/sectors | PK `id`; FK `article_id`, nullable `instrument_id`, nullable `sector_id`; index on `article_id`, `instrument_id` |
| `corporate_events` | Earnings announcements, board meetings, filings | PK `id`; FK `instrument_id`; UNIQUE `(instrument_id, event_type, event_date, source, headline)` |

### User Workspace

| Table | Purpose | Key Constraints / Indexes |
| --- | --- | --- |
| `watchlists` | User-created watchlists | PK `id`; UNIQUE `name` |
| `watchlist_items` | Instruments saved in a watchlist | PK `id`; FK `watchlist_id`, `instrument_id`; UNIQUE `(watchlist_id, instrument_id)` |
| `research_notes` | Personal thesis, catalysts, risks linked to instruments/sectors | PK `id`; nullable FK `instrument_id`, `sector_id`; index on `instrument_id`, `updated_at` |

### Operations & Provenance

| Table | Purpose | Key Constraints / Indexes |
| --- | --- | --- |
| `sync_logs` | Audit trail for every adapter sync (status, counts, hash, errors) | PK `id`; index on `(source, started_at)` |
| `app_metadata` | Key-value operational metadata (schema info, last sync markers) | PK `key` (TEXT) |

---

## 2. Units & Provenance Conventions

- **Dates:** Stored as ISO-8601 `YYYY-MM-DD` strings (`trade_date`, `as_of_date`, `ex_date`, `period_end`, `effective_from`, `effective_to`) for unambiguous calendar comparisons independent of device timezone.
- **Timestamps:** Stored as Drift `DateTimeColumn` (UTC epoch) for `fetched_at`, `created_at`, `updated_at`, `started_at`, `finished_at`, `published_at`.
- **Financial Units:** Always explicit (`currency` e.g. `INR`, `unit` e.g. `CRORE`, `LAKH`, `ACTUAL`, `RATIO`, `PERCENT`).
- **Provenance:** All ingested market/news/filing tables include `source` and `fetched_at`.
- **Migrations:** Managed via `AppDatabase.migration` (`onCreate` creates all tables/indexes; future `onUpgrade` steps will use explicit, tested `schemaVersion` increments).
- **Phase 2 Analytics Note:** Drift schema `v1` was reused without modification. `sector_metrics.source` encodes both source and methodology (`{source}:OFFICIAL_INDEX` or `{source}:EQUAL_WEIGHTED_CONSTITUENTS`). Extended in-memory metrics (`sma100`, `coverage`, rotation quadrants, market regime labels, corporate-action flags) are documented in `docs/ANALYTICS_METHODOLOGY.md`.
