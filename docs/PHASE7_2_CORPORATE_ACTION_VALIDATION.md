# MoneyTalks — Phase 7.2 Corporate Action Validation (7 Live Rows)

**Source:** `https://www.nseindia.com/api/corporates-corporateActions?index=equities` (all 7 live rows returned on 2026-12-29):

| Symbol | Ex-Date | Record Date | Face Value | Subject | Parsed Type | Dividend (INR) |
| --- | --- | --- | ---: | --- | --- | ---: |
| `CANFINHOME` | `29-Dec-2026` | `29-Dec-2026` | 2 | Interim Dividend - Rs 8.50 Per Share | `DIVIDEND` | 8.50 |
| `VAML` | `29-Dec-2026` | `29-Dec-2026` | 1 | Buy Back | `BUYBACK` | — |
| `83GS2042` | `30-Dec-2026` | `30-Dec-2026` | 100 | Interest Payment | `OTHER` | — |
| `IOC` | `30-Dec-2026` | `30-Dec-2026` | 10 | Interim Dividend - Rs 3 Per Share | `DIVIDEND` | 3.00 |
| `RVNL` | `31-Dec-2026` | `31-Dec-2026` | 10 | Interim Dividend - Re 1 Per Share | `DIVIDEND` | 1.00 |
| `IRCON` | `31-Dec-2026` | `31-Dec-2026` | 2 | Interim Dividend - Rs 2 Per Share | `DIVIDEND` | 2.00 |
| `STYLAMIND` | `08-Jan-2027` | `08-Jan-2027` | 5 | Face Value Split (Sub-Division) - From Rs 5/- Per Share To Re 1/- Per Share | `SPLIT` | — |

Note: Only 7 rows were returned by the live rolling-window endpoint on 2026-12-29; zero records were fabricated to pad the count.
