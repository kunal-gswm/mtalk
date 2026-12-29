# Phase 9.3 — Historical Accuracy Report

## Key Fix
- Removed the unsafe `effectiveAvailableDate: p.periodEnd` fallback in `_HistoricalValuationCard` (`lib/features/company/presentation/company_detail_screen.dart`).
- Updated `PointInTimeFinancialPoint.effectiveAvailableDate` to nullable (`String?`).
- Updated `HistoricalValuationService.compute(...)` to **strictly exclude** filings with null/blank `effectiveAvailableDate` and report `excludedUnverifiedCount`.

## Historical Valuation Coverage
- **P/E:** Supported in `HistoricalValuationService` **only** when non-quarterly EPS and a **verified** `effectiveAvailableDate <= tradeDate` exist.
- **P/B and P/S:** Supported mathematically in `HistoricalValuationService` when historical `bookValuePerShare` / `revenuePerShare` and verified `effectiveAvailableDate` exist. Not populated from `financial_periods` inside `_HistoricalValuationCard` because historical point-in-time share counts and verified filing dates are not yet uniformly stored.
- **Current share counts** are **never** silently reused for historical valuations.
