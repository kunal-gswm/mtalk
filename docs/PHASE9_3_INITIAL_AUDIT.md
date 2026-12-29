# Phase 9.3 — Initial Audit

**Date:** 2026-12-29  
**Baseline:** Phase 9.2 complete, Drift schema `v3` (30 tables), `flutter analyze` 0 issues, `flutter test` 104/104 passed, debug APK built cleanly.

## Highest-Priority Finding: Unsafe `periodEnd` Availability Fallback
- **Location:** `lib/core/database/tables/financials_tables.dart` (`FinancialPeriods`), `lib/features/company/presentation/company_detail_screen.dart` (`_HistoricalValuationCard`), and `lib/domain/services/company_intelligence/historical_valuation_service.dart`.
- **Root Cause:** `financial_periods` does **not** have a `filingDate` / `publicationDate` column (only `periodStart`, `periodEnd`, `fetchedAt`). `_HistoricalValuationCard` previously passed `effectiveAvailableDate: p.periodEnd`, silently assuming results were publicly available on the period-end date itself.
- **Impact:** Look-ahead bias! In Indian equities, quarterly/annual results are typically filed 15–60 days after `periodEnd`.
- **Remediation (no schema change required):**
  1. Add optional `filingDate` to `FinancialPeriodSummary` (defaults to `null` when unstored).
  2. Make `PointInTimeFinancialPoint.effectiveAvailableDate` nullable (`String?`) and strictly exclude any filing lacking a verified availability date inside `HistoricalValuationService`.
  3. Expose `excludedUnverifiedCount` on `HistoricalValuationResult` so consumers can explain exactly why observations are unavailable.
  4. Remove the `periodEnd` fallback from `_HistoricalValuationCard`.
