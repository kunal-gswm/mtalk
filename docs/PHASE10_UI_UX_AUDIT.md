# Phase 10 — UI/UX Audit

**Date:** 2026-12-29  
**Baseline:** Phase 9.6 complete, Drift schema `v5` (30 tables), `flutter analyze` 0 issues, `flutter test` 118/118 passed.

## Findings
1. **Missing centralized component themes in `AppTheme`:** Inputs, chips, dialogs, bottom sheets, snackbars, and data tables were styled ad-hoc inside individual screens rather than via `ThemeData`.
2. **Repeated inline section headers:** Uppercase tracked section headings (`WATCHLISTS`, `INVESTMENT THESES`, `RESEARCH NOTES`, etc.) were duplicated across screens with slightly different sizes/padding.
3. **Colour-only status cues:** Thesis statuses and peer-comparison leaders relied primarily on text colour (`AppColors.accent` / `AppColors.positive`) without accompanying icons or pills.
4. **Loading state consistency:** Several screens showed stark circular progress indicators instead of quiet, layout-preserving skeleton cards.
5. **Accessibility polish:** Bottom nav items lacked explicit `Semantics(selected:, button:)` wrappers and subtle selection haptic feedback.
6. **Preserved strengths:** Restrained dark-grey neomorphic palette (`#292A2E`, `#32343A`, `#25262A`), 5-tab `StatefulShellRoute.indexedStack` state preservation, honest `—` rendering for missing financial values, and tabular numerals in `MetricValueText`.

## Scope
Zero business-logic changes, zero schema changes (Drift remains `v5`), zero new dependencies, zero new primary tabs.
