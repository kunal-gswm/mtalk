# Phase 9.4 — Revision Handling Report

- `financial_periods.revisionIdentifier` tracks filing revisions independently without destroying original observations.
- `PointInTimeFinancialService.selectFilingAsOf` orders eligible verified filings by `(periodEnd ASC, effectiveAvailableDate ASC, revisionIdentifier ASC)` and returns the latest filing whose own availability date is `<= asOfDate`.
- A revised filing is therefore **invisible** before its own verified publication date; historical queries strictly see the original filing during the intervening window (verified in `test/phase9_4_provenance_test.dart`).
