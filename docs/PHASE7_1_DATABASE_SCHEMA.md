# MoneyTalks — Phase 7.1 Database Schema (Drift v2)

Added 4 non-destructive tables in `schemaVersion => 2`:

- `shareholding_periods` — filing header, `reporting_period`, `source_record_id`, `revision_identifier`, `is_latest_revision`, `reconciliation_status`.
- `shareholding_line_items` — original + normalized categories (`PROMOTER`, `FII`, `DII`, `PUBLIC`, `EMPLOYEE_TRUST`).
- `corporate_action_adjustments` — `original_action_id`, `action_type`, `ex_date`, `ratio`, `dividend_amount`, `validation_status`.
- `share_capital_history` — `paid_up_equity_capital`, `face_value`, `issued_equity_shares`, `outstanding_shares`, `is_derived`.

All 20 existing `v1` tables remain untouched and preserved during `onUpgrade`.
