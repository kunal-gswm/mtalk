# MoneyTalks — Phase 4.2 Implementation Report

**Date:** 2026-12-29  
**Schema Version:** Drift `v1` (unchanged)

- **XML Engine:** Added `xml: ^6.6.1` and implemented `XbrlParser`, `XbrlConceptRegistry`, `XbrlFinancialValidator`, `XbrlNormalizer`, and `XbrlExtractorAdapter` under `lib/data/adapters/xbrl/`.
- **Real-Company Verification:** Downloaded and inspected **3 real NSE Ind-AS XBRL XML filings** (`VSTTILLERS`, `ANSALAPI`, `NITINFIRE`), confirming namespaces, `OneD` vs `FourD` contexts, `INR` vs `INRPerShare` units, negative values, and rounding decimals.
- **Persistence & Idempotency:** Normalized statements persist directly to `financial_periods` and `financial_line_items` via `Phase4DataRepository.saveFinancialStatement()`, keeping `STANDALONE`/`CONSOLIDATED` and `Q1`–`FY` strictly separated.
- **Tests:** Added `test/phase4_2_xbrl_test.dart` covering contexts, units, negatives, nils, duplicates, malformed facts, unknown concepts, `OneD` vs `FourD`, cumulative quarter derivation, ratio integration, invalid XML, and Drift idempotency.
- **Limitations:** Bank/NBFC-specific taxonomy extensions and full revision-history versioning table (schema v2) remain future enhancements; no device/AVD is attached for runtime verification.
