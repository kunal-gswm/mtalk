# Phase 9.6 — Concept Mapping Report

Verified against `lib/data/adapters/xbrl/xbrl_concept_registry.dart` and all 12 live NSE XML files:
- `RevenueFromOperations` → `REVENUE` (`PNL`)
- `FinanceCosts` → `FINANCE_COSTS` (`PNL`)
- `DepreciationDepletionAndAmortisationExpense` → `DEPRECIATION` (`PNL`)
- `ProfitBeforeTax` → `PBT` (`PNL`)
- `TaxExpense` → `TAX_EXPENSE` (`PNL`)
- `ProfitLossForPeriod` → `PAT` (`PNL`)
- Context `OneD` was observed for the current-period duration across all 12 filings, while MoneyTalks' `XbrlNormalizer` continues selecting by actual context dates rather than assuming `OneD` universally.
