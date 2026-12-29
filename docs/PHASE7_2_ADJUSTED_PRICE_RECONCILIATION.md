# MoneyTalks — Phase 7.2 Adjusted Price Reconciliation

Independently reconciled chained split (`5→1`, factor `0.2`) + bonus (`1:1`, factor `0.5`) series in `test/phase7_2_real_data_validation_test.dart`:
- `2025-01-01` raw `1000.0` → `1000 * 0.2 * 0.5 = 100.0`
- `2025-02-01` raw `200.0` → `200 * 0.5 = 100.0`
- `2025-03-01` raw `100.0` → `100.0`
- Raw OHLCV remains completely immutable.
