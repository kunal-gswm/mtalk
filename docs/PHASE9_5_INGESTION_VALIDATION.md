# Phase 9.5 — Ingestion Validation

- Verified live NSE quarterly JSON (`3,816` rows) and annual JSON (`29` rows) return `seqNumber`, `filingDate`, `broadCastDate` (second-precision timestamp), `exchdisstime`, `fromDate`, `toDate`, `consolidated`, `audited`, `reInd`, and `xbrl`.
- **Format edge case documented:** 18 of 3,816 rows have placeholder XBRL URL ending in `/-` and must be skipped cleanly rather than treated as downloadable XML.
- **Extreme filing lags observed:** Late filers (e.g., `VSTTILLERS` Q3 FY25 filed `30-Jul-2026`, `VIDEOIND` Q3 FY25 filed `25-Jun-2026`) confirm why `periodEnd` must never be substituted for verified publication dates.
