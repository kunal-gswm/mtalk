# MoneyTalks — Phase 7.1 Initial Audit

**Date:** 2026-12-29  
**Baseline:** Drift schema `v1` (20 tables), Phases 0–7 complete (72/72 tests passing).

| Dataset | Phase 7 State | Phase 7.1 Action |
| --- | --- | --- |
| Shareholding disclosures | Parsed in memory (`NseShareholdingAdapter`) | Persist via `shareholding_periods` + `shareholding_line_items` (schema v2) |
| Corporate action adjustments | Computed in memory (`AdjustedPriceEngine`) | Persist via `corporate_action_adjustments` (schema v2) |
| Share capital history | In-memory `ShareCapitalSnapshot` | Persist via `share_capital_history` (schema v2) |
| Dividend total-return adjustment | Flagged unavailable when omitted | Add validated cash-dividend factor `(prevClose - div) / prevClose` with explicit status |
| Reconciliation statuses | Basic anomaly warnings | Add `VERIFIED`, `RECONCILIATION_REQUIRED`, `STALE`, `INCOMPLETE`, `SOURCE_CONFLICT`, `UNAVAILABLE` |
