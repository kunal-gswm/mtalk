# Phase 9.4 — Filing-Date Ingestion Report

- **Source endpoint:** `https://www.nseindia.com/api/corporates-financial-results?index=equities&period=Quarterly` (verified HTTP 200 JSON in prior phases, no cookies/bypass required).
- **Captured metadata on `NseFinancialResultFiling`:** `seqNumber`, `filingDate`, `isRevised`, `xbrlUrl`, `periodStart`, `periodEnd`, `periodType`, `scope`, `isAudited`.
- **Availability-date hierarchy:**
  1. `EXCHANGE_PUBLICATION_TS` (when an actual timestamp exists)
  2. `FILING_DATE` (verified exchange filing date)
  3. `ANNOUNCEMENT_DATE` (official announcement date)
  4. `UNKNOWN` (`null` — never falls back to `periodEnd`)
- **Repository integration:** `CompanyIntelligenceRepository.loadWorkspace` now forwards `filingDate` only when `availabilityDateConfidence != 'UNKNOWN'`.
