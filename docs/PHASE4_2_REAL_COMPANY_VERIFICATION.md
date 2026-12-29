# MoneyTalks — Phase 4.2 Real-Company XBRL Verification

**Verification Date:** 2026-12-29  
**Source:** Official NSE Ind-AS XBRL XML filings retrieved directly from `nsearchives.nseindia.in` (HTTP 200, no cookies/bypass).

| # | Symbol | Company | Period | Scope | Context | Source URL | Revenue (Cr) | Other Income (Cr) | Total Income (Cr) | Expenses (Cr) | PBT (Cr) | PAT (Cr) | Basic EPS | Diluted EPS | Reconciliation |
| --- | --- | --- | --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| 1 | `VSTTILLERS` | V.S.T Tillers Tractors Ltd | `01-Oct-2024` → `31-Dec-2024` | Consolidated | `OneD` | `https://nsearchives.nseindia.in/corporate/xbrl/INDAS_121277_1705282_30072026051753.xml` | 219.10 | -8.85 | 210.25 | 206.41 | 3.60 | 1.28 | 1.48 | 1.47 | **Matches XML** (`2191000000`, `-88500000`, `2102500000`, `2064100000`, `36000000`, `12800000`, `1.48`, `1.47`) |
| 2 | `ANSALAPI` | Ansal Properties & Infrastructure Ltd | `01-Oct-2024` → `31-Dec-2024` | Consolidated | `OneD` | `https://nsearchives.nseindia.in/corporate/xbrl/INDAS_121101_1416215_16042025060847.xml` | 234.39 | 0.77 | 235.16 | 228.94 | 166.87 | 163.22 | 10.51 | 9.88 | **Matches XML** (`2343900000`, `7700000`, `2351600000`, `2289400000`, `1668700000`, `1632200000`, `10.51`, `9.88`) |
| 3 | `NITINFIRE` | Nitin Fire Protection Industries Ltd | `01-Oct-2024` → `31-Dec-2024` | Consolidated | `OneD` | `https://nsearchives.nseindia.in/corporate/xbrl/INDAS_121092_1405515_29032025025828.xml` | 6.7861 | 3.8189 | 10.6050 | 3.9213 | 978.9986 | 979.0135 | 33.50 | 33.50 | **Matches XML** (`67861000`, `38189000`, `106050000`, `39213000`, `9789986000`, `9790135000`, `33.50`, `33.50`) |

### Notes
- `VSTTILLERS` includes **negative** `OtherIncome` (`-8.85 Cr`), confirming negative-fact handling.
- `ANSALAPI` and `NITINFIRE` exhibit large gaps between `TotalIncome - Expenses` and `PBT` due to exceptional/discontinued/other items — confirming why `XbrlFinancialValidator` reports `WARNING` rather than rejecting legitimate filings.
- All three filings report monetary facts in raw `INR` (`decimals="-5"`) and EPS in `INRPerShare` (`decimals="INF"`).
