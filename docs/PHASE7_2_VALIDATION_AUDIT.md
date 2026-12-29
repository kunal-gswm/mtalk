# MoneyTalks — Phase 7.2 Validation Audit

**Date:** 2026-12-29  
**Defects Found & Fixed During Live Multi-Company Validation:**
1. **`NseShareholdingAdapter` `revisedData` format:** Live NSE JSON uses `"Revised"` (not `"Y"`). Updated parser to recognize both `"Y"` and `"REVISED"` (case-insensitive). Caught on `BMWVENTLTD` and `SUNTECK` (107 live revised rows!).
2. **`NseCorporateActionsAdapter` singular `"Re"` currency prefix:** Live NSE JSON uses `"Interim Dividend - Re 1 Per Share"` on `RVNL`. Updated regex from `Rs\.?` to `(?:Rs|Re)\.?`.
