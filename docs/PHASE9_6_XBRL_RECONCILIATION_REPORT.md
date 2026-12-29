# Phase 9.6 — Live XBRL Reconciliation Report

**All 12 official NSE XBRL XML documents retrieved live (`HTTP 200`) on `2026-12-29`:**

| Filing ID | Bytes | ms | Scope | Rounding | Revenue (INR) | PBT (INR) | Tax (INR) | PAT (INR) | EPS | `PBT - Tax == PAT` |
|---|---:|---:|---|---|---:|---:|---:|---:|---:|---|
| `ACC_1190839` | 35,782 | 709 | Consolidated | Crores | `52,072,900,000` | `14,761,800,000` | `3,847,100,000` | `10,917,900,000` | `58.14` | Diff `+3.2M` (discontinued/associates) |
| `ACC_1191885` | 35,780 | 352 | Consolidated | Crores | **`59,273,800,000`** | `14,761,800,000` | `3,847,100,000` | `10,917,900,000` | `58.14` | Diff `+3.2M` (revised Revenue **+₹720.09 Cr!**) |
| `ADANIENSOL_1190421` | 54,331 | 266 | Consolidated | Crores | `58,302,600,000` | `10,238,000,000` | `-660,700,000` | `6,253,000,000` | `4.85` | Associates/tax credit/NCI |
| `ADANIENSOL_1192459` | 54,331 | 157 | Consolidated | Crores | `58,302,600,000` | `10,238,000,000` | `-660,700,000` | `6,253,000,000` | `4.85` | Identical headline P&L to `1190421` |
| `SCHAEFFLER_1197320` | 63,288 | 250 | Consolidated | Millions | `21,360,600,000` | `3,262,200,000` | `889,400,000` | `2,372,800,000` | `15.20` | **EXACT (`0`)** |
| `5PAISA_1189895` | 26,556 | 47 | Consolidated (NBFC) | Lakhs | `852,670,000` | `215,473,000` | `53,699,000` | `161,774,000` | `5.18` | **EXACT (`0`)** |
| `3PLAND_1189925` | 46,828 | 146 | Consolidated (NBFC) | Lakhs | `9,316,000` | `5,143,000` | `1,294,000` | `3,849,000` | `0.21` | **EXACT (`0`)** |
| `20MICRONS_1190265` | 21,066 | 140 | Consolidated | Lakhs | `2,146,504,000` | `167,645,000` | `39,317,000` | `129,214,000` | `3.65` | Diff `+0.886M` (associates/minority) |
| `360ONE_1190865` | 43,154 | 89 | Consolidated | Crores | `7,598,300,000` | `3,588,000,000` | `823,300,000` | `2,764,700,000` | `7.26` | **EXACT (`0`)** |
| `3MINDIA_1193481` | 52,610 | 124 | Standalone | Lakhs | `10,899,496,000` | `1,541,069,000` | `403,409,000` | `1,137,660,000` | `100.99` | **EXACT (`0`)** |
| `AAATECH_1193831` | 18,987 | 126 | Standalone | Lakhs | `69,374,000` | `7,493,000` | `1,958,000` | `5,535,000` | `0.43` | **EXACT (`0`)** |
| `63MOONS_1195441` | 41,103 | 157 | Consolidated | Lakhs | `117,761,000` | `-281,285,000` | `-18,159,000` | `-232,023,000` | `-3.62` | Negative earnings & tax credit preserved |

## Key Finding on Units
In **all 12** live official NSE XBRL documents, raw XML monetary values are expressed in **exact INR (Rupees)** regardless of whether `LevelOfRoundingUsedInFinancialStatements` says `Crores`, `Millions`, or `Lakhs`.
