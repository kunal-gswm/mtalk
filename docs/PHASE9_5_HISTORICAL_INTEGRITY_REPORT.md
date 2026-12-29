# Phase 9.5 — Historical Integrity Report

- **Coexisting revisions:** Verified on file-backed SQLite after `v4 → v5` migration (`ACC` Q3 FY25 `1190839` vs `1191885`).
- **Temporal isolation:** Original filings stay visible from their own availability date; revised filings stay invisible until their own verified publication timestamp.
- **Tie ambiguity:** Exposed explicitly (`hasAmbiguousTie = true`) when multiple filings share identical `(periodEnd, effectiveAvailableDate, publicationTimestamp)`.
- **Share capital:** Strict `filingDate <= asOfDate` rule preserved; issued and outstanding shares remain strictly separated.
