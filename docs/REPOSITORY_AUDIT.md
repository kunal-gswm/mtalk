# MoneyTalks — Existing GitHub Repository Audit

**Audit Date:** 2026-12-29  
**Purpose:** Evaluate open-source Indian stock market data libraries before designing MoneyTalks' data ingestion layer.  
**Method:** Direct inspection of GitHub API metadata, commit history, open issues, directory trees, license files, dependency manifests, and selected source files.

> **Important:** All five required candidates plus one additional active benchmark (`BennyThadikaran/NseIndiaApi`) are **Python** libraries. No mature, actively maintained native **Dart/Flutter** NSE/BSE market-data package exists on pub.dev as of this audit.

---

## 1. Comparison Matrix

| Repository | Stars / Forks | Open Issues | Last Pushed | License | Language | Test Files | Primary Coverage | Dependencies | Decision |
| --- | ---: | ---: | --- | --- | --- | ---: | --- | --- | --- |
| [jugaad-py/jugaad-data](https://github.com/jugaad-py/jugaad-data) | 614 / 220 | 33 | 2026-11-21 | YOLO v2 (Public Domain) | Python ≥ 3.9 | 21 | NSE Bhavcopy, Live, Historical, RBI, AMFI, Annual Reports | `requests`, etc. (via `requirements.txt`) | **Port useful ideas to Dart** (reference) |
| [RuchiTanmay/nselib](https://github.com/RuchiTanmay/nselib) | 184 / 88 | 8 | 2026-07-18 | Apache-2.0 | Python 3 | 2 | NSE CM, Derivatives, Debt, Indices, FII/DII, Bhavcopy | `requests`, `pandas`, `scipy`, `pandas_market_calendars`, `pypdf` | **Port useful ideas to Dart** (reference) |
| [shramadeepd/bhavkit](https://github.com/shramadeepd/bhavkit) | 1 / 0 | 0 | 2026-09-18 | MIT | Python ≥ 3.11 | 13 | NSE CM/IDX/FO/DELIV Bhavcopy, equity master, validation | `duckdb`, `httpx`, `polars`, `pyarrow`, `pydantic`, `rich`, `typer` | **Port useful ideas to Dart** (architecture reference) |
| [RuchiTanmay/bseindia](https://github.com/RuchiTanmay/bseindia) | 9 / 7 | 1 | 2026-04-23 | Apache-2.0 | Python ≥ 3.10 | 0 | BSE equity, derivatives, security list CSV | `requests`, `pandas`, `xlrd`, `numpy`, `bs4`, `lxml` | **Reject** (low maturity, no tests, missing constituents) |
| [aeron7/nsepython](https://github.com/aeron7/nsepython) | 381 / 166 | 5 | 2026-10-07 | **GPL-3.0** | Python 3 | 0 | Unofficial NSE REST API, option chains, live indices, MCP | `requests`, `curl_cffi`, `pandas`, `scipy` | **Reject** (GPL-3.0 copyleft, no tests, `curl_cffi` focus) |
| [BennyThadikaran/NseIndiaApi](https://github.com/BennyThadikaran/NseIndiaApi) *(extra)* | 177 / 50 | 0 | 2026-12-23 | **GPL-3.0** | Python ≥ 3.8 | 11 | Modern NSE REST API, cookie store, retry, throttling | `httpx`, `pyrate-limiter` | **Port concepts only** (no code copying due to GPL-3.0) |

---

## 2. Detailed Repository Findings

### 2.1 `jugaad-py/jugaad-data`

- **URL:** https://github.com/jugaad-py/jugaad-data
- **Latest Activity:** `0e8dc51` (2026-11-21) — v0.37.4 (`Add NSELive.annual_reports`). Active maintenance with CI workflows (`run-tests.yml`, `publish.yml`).
- **Open Issues (33):** Notable active issues include:
  - `#155`: Add 2027 NSE capital market trading holidays.
  - `#154`: `priceInfo` price fields lost on `stock_quote`.
  - `#153`: **Holiday stale-data bug** — reject full bhavcopy served by NSE for another date (critical real-world edge case).
  - `#151/#152`: Insider trading (SEBI PIT) filings.
- **License:** `LICENSE.YOLO.md` (YOLO License v2 — explicit public domain dedication). Permissive for learning and reference, though non-OSI/non-standard for enterprise redistribution.
- **Test Coverage:** Strongest among all candidates (21 test-related files including HTML fixtures for RBI scraping, `test_amfi.py`, `test_bhav.py`).
- **Rate Limiting / Caching / Retry:** Uses local file caching to avoid repeated hits; CLI (`jdata`) for batch downloads.
- **Assessment:** Best overall reference for **endpoint shapes, RBI/AMFI public sources, and edge cases** (like holiday stale-data validation).
- **Decision:** **Port useful implementation ideas to Dart.** Do not embed Python runtime in Android.

### 2.2 `RuchiTanmay/nselib`

- **URL:** https://github.com/RuchiTanmay/nselib
- **Latest Activity:** `e3b22ad` (2026-07-18) — v2.5.1 (FII/DII bug fix & index period fix).
- **Open Issues (8):** Notable issues:
  - `#128/#127`: Missing NSE security identifier / ISIN in `equity_list()`.
  - `#126`: SME bhavcopy filename date formatting bug.
  - `#104`: `ModuleNotFoundError: No module named 'nse_config'` in `nselib.indices`.
  - `#102`: Index data returning only 4–5 months.
- **License:** **Apache-2.0** (clean, permissive).
- **Dependencies:** Heavy data-science stack (`pandas`, `scipy`, `pandas_market_calendars`, `pypdf`).
- **Test Coverage:** Minimal (only 2 test files: `test_capital_market_get_func.py`, `test_indices_config.py`).
- **Code Observation:** In `nselib/constants.py`, `bhavcopy_old` holds **UDiFF** columns (`TradDt`, `TckrSymb`, ...) while `bhavcopy_new` holds **legacy** columns (`TIMESTAMP`, `SYMBOL`, ...) — an inverted naming pitfall to avoid copying blindly.
- **Decision:** **Port useful implementation ideas to Dart** (column mappings, NSE report endpoints, FII/DII activity concepts).

### 2.3 `shramadeepd/bhavkit`

- **URL:** https://github.com/shramadeepd/bhavkit
- **Latest Activity:** `c742dd4` (2026-09-18) — v0.1.4. Cleanly engineered, typed Python project, though very new with 1 star / 0 forks.
- **Open Issues (0):** No community battle-testing yet.
- **License:** **MIT** (clean, permissive).
- **Test Coverage:** Strong relative to size (13 test files covering calendar, cleaning, config, DB, download, export, ingest, metadata).
- **Strengths (Architectural Patterns):**
  - Clean `Source` abstraction (`sources/base.py`) resolving `(product, date)` to a remote URL or local file.
  - Async downloads with retries, **exponential backoff + jitter**, polite rate limiting, resumable on-disk cache.
  - Idempotent upserts keyed on content hash (`sha256`).
  - Built-in anomaly flags (invalid OHLC, extreme moves, delivery mismatches) and gap detection.
  - Offline mode using local pre-downloaded mirrors.
- **Risks:** Very young repo (created 2026-09-18), solo maintainer, DuckDB/Polars stack not suitable for mobile.
- **Decision:** **Port useful implementation ideas to Dart** (specifically its `Source` adapter interface, SHA-256 idempotency, OHLC validation, and backoff/jitter patterns).

### 2.4 `RuchiTanmay/bseindia`

- **URL:** https://github.com/RuchiTanmay/bseindia
- **Latest Activity:** `dd97a8b` (2026-04-23) — v1.1.
- **Open Issues (1):** `#7`: BSE indices and their constituents required (core MoneyTalks need missing).
- **License:** **Apache-2.0**.
- **Dependencies:** `requests`, `pandas`, `xlrd`, `numpy`, `bs4`, `lxml` (heavy HTML/Excel parsing stack).
- **Test Coverage:** **0 test files.**
- **Decision:** **Reject** as a dependency or primary reference. Only keep BSE URL/format awareness when designing our future BSE adapter.

### 2.5 `aeron7/nsepython`

- **URL:** https://github.com/aeron7/nsepython
- **Latest Activity:** `32d82ea` (2026-10-07).
- **Open Issues (5):** Broken Nifty Indices fetchers after API migration (`#79`), multiple missing/broken functions (`#75`), `OI_Chain_builder` issue (`#80`).
- **License:** **GPL-3.0 (strong copyleft).** Incompatible with flexible redistribution or closed-source licensing if code is linked or copied.
- **Dependencies:** Includes `curl_cffi` (impersonation library for bypassing TLS fingerprinting — inappropriate for MoneyTalks' compliance rules).
- **Test Coverage:** **0 test files.**
- **Decision:** **Reject.** Copyleft license, zero automated tests, broken index fetchers, and relies on anti-bot circumvention patterns we explicitly avoid.

### 2.6 Bonus Candidate: `BennyThadikaran/NseIndiaApi`

- **URL:** https://github.com/BennyThadikaran/NseIndiaApi
- **Latest Activity:** 2026-12-23 — v5.3.0 (very actively maintained, 0 open issues).
- **License:** **GPL-3.0 (strong copyleft).**
- **Test Coverage:** 11 test files covering `cookie_store`, `retry`, `transport`, financial results, option chain, and reports.
- **Dependencies:** Lightweight (`httpx`, `pyrate-limiter`).
- **Decision:** **Port high-level architectural concepts only** (clean separation of `transport`, `retry`, `cookie_store`, and rate limiting). Do **not** copy code due to GPL-3.0.

---

## 3. Dart / Flutter Ecosystem Check

A search of `pub.dev` and GitHub confirmed there is **no maintained, comprehensive Dart package** for NSE/BSE Bhavcopies, Nifty 500 constituents, or corporate filings. Existing packages are limited to general charting (`fl_chart`, `market_chart`, `financial_chart`) and Indian currency formatting helpers.

Therefore, MoneyTalks should build a thin, modular, **native Dart adapter layer** over `Dio` and `Drift`, incorporating the best verified architectural ideas from `jugaad-data`, `nselib`, and `bhavkit`.

---

## 4. Verification Note on Live Exchange Endpoints

During Phase 0 we did **not** run live scraping tests against NSE/BSE websites (no runtime ingestion code is implemented in this phase). All repository assessments are based on GitHub repository contents, commit history, issue trackers, and documentation as of 2026-12-29. Live endpoint availability, response headers, and exact CSV/ZIP schemas must be verified during **Phase 1 (Data Ingestion Foundation)**.
