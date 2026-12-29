# MoneyTalks — Data Source Strategy

**Version:** 0.1.0 (Phase 0)  
**Target Coverage:** Nifty 500 equities + major sector indices (End-of-Day)  
**Budget:** ₹0 / Free public sources only (no paid market-data APIs)

---

## 1. Architecture Decision: Native Dart Ingestion vs. Python Runtime

### Options Evaluated

| Option | Description | Pros | Cons | Verdict |
| --- | --- | --- | --- | --- |
| **A. Native Dart Adapters** *(Selected)* | Build lightweight `Dio`-based adapters directly inside Flutter (`lib/data/adapters/`), porting proven design ideas from audited Python repos. | Zero backend cost; single language & toolchain; works offline-first on Android with `WorkManager`; minimal APK size; no IPC or server hosting. | Must write CSV/ZIP/RSS parsers in Dart; exchange endpoint updates require app updates or remote config. | **Selected** |
| **B. Embedded Python Runtime** (e.g., Chaquopy) | Ship Python + `jugaad-data`/`nselib` inside the Android APK. | Could call Python libs directly. | Adds 40–100+ MB to APK; heavy dependencies (`pandas`, `scipy`, `numpy`); brittle native builds; complex Play/Android compatibility. | **Rejected** |
| **C. Separate Local Desktop / Hosted Backend** | Run Python ingestion on a PC/VPS/GitHub Action and sync SQLite/JSON to phone. | Easy to run `jugaad-data`/`bhavkit`; isolates scraping changes from APK. | Requires external machine, scheduler, or cloud hosting; breaks standalone Android-only goal. | **Optional future fallback** |

### Final Decision

**Adopt Option A (Native Dart Adapters) for Android-only standalone operation.** Keep the adapter interface clean (`MarketDataAdapter`) so that if an exchange later introduces restrictions that block mobile HTTP clients, a **lightweight external fetcher (Option C)** can be swapped in behind the same interface without changing the database, domain, or UI layers.

---

## 2. Prioritized Free Public Sources

1. **NSE Official Public Archives & Bhavcopy Files (Primary EOD Prices)**
   - CM UDiFF Bhavcopy (CSV/ZIP) and full equity security-wise bhavcopy with delivery stats (`sec_bhavdata_full_DDMMYYYY.csv`).
   - Rationale: Official, structured EOD files covering all NSE equities including Nifty 500, with OHLC, volume, turnover, trades, and deliverable quantity.
2. **NSE Index Information & Constituents**
   - Nifty 500 and major sector indices (e.g., Nifty Bank, IT, Pharma, Auto, FMCG, Metal, Realty, Energy, Fin Services, Media, PSU Bank).
   - Official constituent CSV lists and daily index OHLC/PE/PB/Div Yield reports where publicly accessible.
3. **BSE Public Market Information (Secondary / Cross-Reference)**
   - Public BSE security list and EOD bhavcopy as a fallback or cross-check for dual-listed companies and BSE-specific filings.
4. **Official Company Announcements & Corporate Filings**
   - NSE/BSE public corporate action and announcement feeds for dividends, splits, bonuses, results, and material events.
5. **RBI & Government Macroeconomic Sources**
   - Public RBI pages/reports (policy rates, FX reference, bond yields) and official macro releases.
6. **Public Financial News RSS Feeds**
   - Reputable Indian business/market news RSS feeds for market context and company-linked news (storing headline, link, timestamp, source, and short summary only — not republishing full copyrighted articles).

---

## 3. Common Adapter Design & Safety Rules

Every source integration must implement a shared contract under `lib/data/adapters/`:

- **Conservative Request Pacing:** Minimum delay between requests (e.g., 1.5–3s with jitter); no aggressive parallel scraping.
- **Caching:** Persist raw downloaded payloads/hashes locally (`sha256`) so repeated runs for the same trading date are idempotent no-ops.
- **Retry Policy:** Retry only transient failures (network timeouts, HTTP 429/5xx) using exponential backoff with jitter and a low max-retry cap. Never retry 4xx client/access-denied responses in a loop.
- **Schema / Format Change Detection:** Validate required CSV columns, JSON keys, or RSS tags before parsing. On mismatch, log a structured error in `sync_logs` and abort ingestion cleanly.
- **Data Integrity & Holiday Validation:**
  - Verify the **internal trade date** inside every downloaded Bhavcopy against the requested date (prevents the known NSE holiday bug where HTTP 200 serves the prior day's file).
  - Check OHLC invariants (`low <= open, close <= high`, non-negative volume/turnover).
  - **Never silently overwrite** valid stored data with malformed or empty responses.
- **Provenance Tracking:** Every persisted row records `source`, `fetched_at` (retrieval timestamp), and `data_date` / `trade_date` where applicable.
- **Graceful Degradation:** If a source is unavailable, serve cached SQLite data offline and surface the last successful sync timestamp in the UI.
- **Compliance Boundary:** **Never** bypass authentication, CAPTCHAs, bot challenges, TLS fingerprinting controls, or IP blocks.

---

## 4. Usage Restrictions & Legal Considerations

- **Personal use does not grant unrestricted redistribution rights.** Exchange websites (NSE India, BSE India) publish Terms of Use restricting automated bulk redistribution, commercial re-use, and high-frequency scraping.
- MoneyTalks is designed strictly for **single-user personal research**, fetching **EOD data once per trading day** (no intraday polling, no multi-user redistribution, no cloud re-hosting of exchange data).
- News RSS adapters store **metadata and links** only, attributing each publisher and opening full articles in the source's own page/browser.
- Source availability and terms may change at any time; each adapter must remain independently toggleable.

---

## 5. Open Risks & Mitigations

| Risk | Impact | Mitigation |
| --- | --- | --- |
| NSE/BSE blocks direct mobile HTTP requests or changes headers/URLs | High | Conservative pacing, graceful failure, offline cache; future optional personal PC/GitHub-Action fetcher behind same adapter interface. |
| UDiFF/CSV schema changes | Medium | Strict header validation + fixture-based unit tests + `sync_logs` alerting. |
| Holiday stale-data served with HTTP 200 | High | Always validate internal row date column before inserting. |
| Missing/stale Nifty 500 constituent changes | Medium | Versioned `index_constituents` with `effective_from` / `effective_to` dates. |
| Corporate actions (splits/bonuses) distort historical charts | High | Dedicated `corporate_actions` table; keep raw EOD prices immutable and compute adjustments transparently in analytics layer. |

---

## 6. Verified Live Endpoints (Phase 1 — Verified 2026-12-29)

All endpoints below were tested directly from `nsearchives.nseindia.com` using standard browser-like HTTP headers (no cookies, no CAPTCHA, no anti-bot circumvention):

| Dataset | Verified URL Pattern | Status / Content-Type | Verified Columns / Notes |
| --- | --- | --- | --- |
| NSE Full Equity Bhavcopy (with Delivery) | `https://nsearchives.nseindia.com/products/content/sec_bhavdata_full_{DDMMYYYY}.csv` | HTTP 200 / `text/csv` (317 KB for `2025-01-02`) | `SYMBOL, SERIES, DATE1, PREV_CLOSE, OPEN_PRICE, HIGH_PRICE, LOW_PRICE, LAST_PRICE, CLOSE_PRICE, AVG_PRICE, TTL_TRD_QNTY, TURNOVER_LACS, NO_OF_TRADES, DELIV_QTY, DELIV_PER`. `TURNOVER_LACS` multiplied by `100000` for INR actuals. `DATE1` format is `DD-MMM-YYYY`. `-` means unavailable delivery (e.g., `BE` series). |
| NSE UDiFF Equity Bhavcopy (ZIP) | `https://nsearchives.nseindia.com/content/cm/BhavCopy_NSE_CM_0_0_0_{YYYYMMDD}_F_0000.csv.zip` | HTTP 200 / `application/zip` (171 KB ZIP / 507 KB CSV for `2025-01-02`) | `TradDt,BizDt,Sgmt,Src,FinInstrmTp,FinInstrmId,ISIN,TckrSymb,SctySrs,...,OpnPric,HghPric,LwPric,ClsPric,LastPric,PrvsClsgPric,...,TtlTradgVol,TtlTrfVal,TtlNbOfTxsExctd,...`. `TradDt` is ISO `YYYY-MM-DD`. |
| NSE Nifty 500 + 10 Sector Indices | `https://nsearchives.nseindia.com/content/indices/ind_{slug}list.csv` | HTTP 200 / `text/csv` | Verified slugs: `nifty500`, `niftybank`, `niftyit`, `niftypharma`, `niftyauto`, `niftyfmcg`, `niftymetal`, `niftyrealty`, `niftyenergy`, `niftyfinance`, `niftypsubank`. Columns: `Company Name,Industry,Symbol,Series,ISIN Code`. Weights are not supplied in these CSVs → stored as `NULL`. |

### Known Failure Scenarios & Handling

- **Holiday stale-data (HTTP 200):** If the internal `DATE1`/`TradDt` in a Bhavcopy does not match the requested date, `BhavcopyValidator` rejects the entire file before writing to SQLite.
- **Format/header changes:** Missing mandatory CSV columns raise `FormatChangeFailure` and log cleanly in `sync_logs`.
- **Corrupted cache entries:** `ResponseCache` verifies file size + SHA-256 on every read and deletes corrupted files automatically.
- **Corrected files:** Different SHA-256 for the same `(source, tradeDate)` updates existing rows inside a single SQLite transaction only after full validation passes. Identical SHA-256 is skipped as an idempotent replay.
