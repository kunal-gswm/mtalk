# Phase 9.3 — Data Provenance Report

## Pipeline Trace
`External Source → Adapter → Parser → Validation → Normalization → SQLite (Drift v3) → Repository → Analytics → UI`

| Dataset | Source ID & Retrieval Time | Temporal Context | Scope / Unit | Gap / Limitation |
|---|---|---|---|---|
| `daily_prices` | `source`, `fetchedAt` | `tradeDate` | INR | Preserves raw OHLCV immutably |
| `financial_periods` / `financial_line_items` | `source`, `fetchedAt` | `periodStart`, `periodEnd`, `periodType` | `scope`, `currency`, `unit` | **No `filingDate` column in schema `v3`**; treated as unknown (`null`) in point-in-time valuation |
| `shareholding_periods` / `shareholding_line_items` | `source`, `sourceRecordId`, `sourceUrl`, `retrievalTimestamp` | `reportingPeriod`, `filingDate` | `isLatestRevision`, `reconciliationStatus` | Full revision history preserved |
| `corporate_action_adjustments` | `source`, `sourceUrl`, `retrievalTimestamp` | `announcementDate`, `exDate`, `recordDate`, `effectiveDate` | `currency`, `validationStatus`, `revisionIdentifier` | Preserves original action ID |
| `share_capital_history` | `source`, `sourceUrl`, `retrievalTimestamp` | `effectiveDate`, `filingDate` | `isDerived` flag | Explicitly separates `issuedEquityShares` vs `outstandingShares` |
| `news_articles` / `corporate_events` | `source`, `url`, `fetchedAt` | `publishedAt` / `eventDate` | Categorized separately | Never conflates RSS news with official exchange filings |
