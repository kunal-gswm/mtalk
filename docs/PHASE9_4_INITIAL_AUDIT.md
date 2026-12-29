# Phase 9.4 — Initial Audit & Schema Migration Rationale

**Date:** 2026-12-29  
**Baseline:** Phase 9.3 complete, Drift schema `v3` (30 tables), `flutter analyze` 0 issues, `flutter test` 108/108 passed.

## Root Cause Confirmed
- `NseFinancialResultsAdapter` (`lib/data/adapters/nse/nse_financial_results_adapter.dart`) **already parses** `seqNumber`, `filingDate`, `isRevised`, `xbrlUrl`, `periodStart`, `periodEnd`, `periodType`, `scope`, and `isAudited` from NSE's public JSON endpoint (`https://www.nseindia.com/api/corporates-financial-results?index=equities&period=Quarterly`, HTTP 200, no cookies required).
- However, `financial_periods` in Drift schema `v3` lacks columns for `filingDate`, `publicationTimestamp`, `sourceAnnouncementId`, `sourceUrl`, `revisionIdentifier`, and `availabilityDateConfidence`, causing this verified metadata to be dropped during SQLite persistence.

## Minimal Drift Schema `v4` Migration Plan (Zero New Tables — 30 Tables Preserved)
Extend `FinancialPeriods` (`lib/core/database/tables/financials_tables.dart`) non-destructively via `m.addColumn(...)`:
1. `filingDate` (`TEXT NULL`) — ISO `YYYY-MM-DD`; existing `v3` rows remain `NULL`.
2. `publicationTimestamp` (`TEXT NULL`) — exact timestamp only when provided by the source (never invented from date-only fields).
3. `sourceAnnouncementId` (`TEXT NULL`) — e.g., NSE `seqNumber`.
4. `sourceUrl` (`TEXT NULL`) — e.g., official `xbrlUrl`.
5. `revisionIdentifier` (`TEXT NOT NULL DEFAULT '1'`) — distinguishes original vs revised filings.
6. `availabilityDateConfidence` (`TEXT NOT NULL DEFAULT 'UNKNOWN'`) — `EXCHANGE_PUBLICATION_TS`, `FILING_DATE`, `ANNOUNCEMENT_DATE`, or `UNKNOWN`.

Also add index `idx_financial_periods_inst_filing (instrument_id, filing_date)` for fast point-in-time queries.
