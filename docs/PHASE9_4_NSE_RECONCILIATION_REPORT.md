# Phase 9.4 — NSE Reconciliation Report

**Status:** Infrastructure complete; new live multi-company scraping was **not** executed in this offline automated run.

- Prior verified live NSE endpoints and filings (Phase 4.2 & 7.2):
  - `https://www.nseindia.com/api/corporates-financial-results?index=equities&period=Quarterly` (6 XBRL filings parsed & validated: `VSTTILLERS`, `ANSALAPI`, `NITINFIRE`, `DHARAN`, `SCHAEFFLER`, `HEXT`).
  - `https://www.nseindia.com/api/corporate-share-holdings-master?index=equities` (15 diverse companies validated to `100.00%`).
- **New 10-company live filing-date reconciliation table:** Marked **unverified** for this run to avoid fabricating live source evidence. Populate once run with live network access against official NSE disclosures.
