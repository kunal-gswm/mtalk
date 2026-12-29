# MoneyTalks — Phase 4.3 XBRL Coverage Report

**Verification Date:** 2026-12-29  
**Total Real NSE Ind-AS XBRL Filings Verified (Cumulative Phases 4.2 + 4.3):** **6**

| # | Symbol | Period | Type | Scope | Size / Contexts | Parse Time | Revenue (INR) | PAT (INR) | Basic EPS | Notes |
| --- | --- | --- | --- | --- | --- | ---: | ---: | ---: | ---: | --- |
| 1 | `VSTTILLERS` | `01-Oct-2024` → `31-Dec-2024` | Quarterly | Consolidated | 19.9 KB | — | 2,191,000,000.00 | 12,800,000.00 | 1.48 | Negative `OtherIncome` verified |
| 2 | `ANSALAPI` | `01-Oct-2024` → `31-Dec-2024` | Quarterly | Consolidated | 20.3 KB | — | 2,343,900,000.00 | 1,632,200,000.00 | 10.51 | Exceptional/other PBT bridge |
| 3 | `NITINFIRE` | `01-Oct-2024` → `31-Dec-2024` | Quarterly | Consolidated | 20.3 KB | — | 67,861,000.00 | 9,790,135,000.00 | 33.50 | Exceptional/debt write-back PBT bridge |
| 4 | `DHARAN` | `01-Oct-2024` → `31-Dec-2024` | Quarterly | Consolidated | 39.4 KB / 28 CTXs | 154 ms | 10,896,000.00 | **-200,270,000.00** | **-0.02** | **Loss-making quarter** (negative PAT & EPS) |
| 5 | `SCHAEFFLER` | `01-Jan-2024` → `31-Dec-2024` | **Annual** | Consolidated | 63.3 KB / 19 CTXs | 313 ms | 21,360,600,000.00 | 2,372,800,000.00 | 15.20 | Annual filing (`FY`), calendar year |
| 6 | `HEXT` | `01-Jan-2024` → `31-Dec-2024` | **Annual** | Consolidated | **89.1 KB / 53 CTXs** | **70 ms** | 31,544,000,000.00 | 3,207,000,000.00 | 5.25 | Multi-context annual filing |

### Observed Limitations
- In the sampled window, `corporates-financial-results?period=Annual` returned 29 filings (`SCHAEFFLER`, `HEXT` verified); standalone and `reInd=Y` filings were not present in the first slice of the live feed returned at inspection time. Zero examples were fabricated.
