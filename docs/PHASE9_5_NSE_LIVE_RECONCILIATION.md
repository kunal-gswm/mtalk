# Phase 9.5 — Live NSE Filing-Date Reconciliation

**Retrieved live:** `2026-12-29` (HTTP 200 JSON, zero cookies/bypass).

## Endpoints Verified
1. **Quarterly:** `https://www.nseindia.com/api/corporates-financial-results?index=equities&period=Quarterly` → **3,816 rows** (`3,798` valid XBRL URLs, `18` placeholder `/-`, **122 multi-filing groups** sharing `(symbol, toDate, consolidated)`).
2. **Annual:** `https://www.nseindia.com/api/corporates-financial-results?index=equities&period=Annual` → **29 rows** (e.g., `SCHAEFFLER`, `seqNumber=1197320`, `toDate=31-Dec-2024`, `broadCastDate=25-Mar-2025 12:28:50`).

## 10-Company Diverse Sample (Official Live NSE Records)

| # | Symbol | Company | ISIN | Seq # | Period End | Official `filingDate` | `broadCastDate` | Scope | Result |
|---|---|---|---|---|---|---|---|---|---|
| 1 | `20MICRONS` | 20 Microns Ltd | `INE144J01019` | `1190265` | `31-Dec-2024` | `23-Jan-2025 13:13` | `23-Jan-2025 13:13:12` | Consolidated | Verified (XBRL present) |
| 2 | `21STCENMGM` | 21st Century Mgmt Services | `INE253B01015` | `1193297` | `31-Dec-2024` | `07-Feb-2025 16:52` | `07-Feb-2025 16:52:21` | Consolidated | Verified (XBRL present) |
| 3 | `360ONE` | 360 ONE WAM Ltd | `INE466L01020` | `1190865` | `31-Dec-2024` | `28-Jan-2025 14:27` | `28-Jan-2025 14:27:04` | Consolidated | Verified (XBRL present) |
| 4 | `3IINFOLTD` | 3i Infotech Ltd | `INE748C01038` | `1191373` | `31-Dec-2024` | `29-Jan-2025 20:35` | `29-Jan-2025 20:35:54` | Non-Consolidated | Verified (XBRL present) |
| 5 | `3MINDIA` | 3M India Ltd | `INE470A01017` | `1193481` | `31-Dec-2024` | `07-Feb-2025 19:51` | `07-Feb-2025 19:51:34` | Non-Consolidated | Verified (XBRL present) |
| 6 | `3PLAND` | 3P Land Holdings Ltd | `INE105C01023` | `1189925` | `31-Dec-2024` | `18-Jan-2025 15:55` | `18-Jan-2025 15:55:07` | Consolidated (`reInd=F`) | Verified (NBFC XBRL) |
| 7 | `5PAISA` | 5Paisa Capital Ltd | `INE618L01018` | `1189895` | `31-Dec-2024` | `17-Jan-2025 18:28` | `17-Jan-2025 18:28:29` | Consolidated (`reInd=F`) | Verified (NBFC XBRL) |
| 8 | `63MOONS` | 63 moons technologies | `INE111B01023` | `1195441` | `31-Dec-2024` | `13-Feb-2025 12:37` | `13-Feb-2025 12:37:44` | Consolidated | Verified (XBRL present) |
| 9 | `A2ZINFRA` | A2Z Infra Engineering | `INE619I01012` | `1195681` | `31-Dec-2024` | `13-Feb-2025 16:36` | `13-Feb-2025 16:36:54` | Consolidated | Verified (XBRL present) |
| 10 | `AAATECH` | Aaa Technologies Ltd | `INE0D0U01013` | `1193831` | `31-Dec-2024` | `10-Feb-2025 13:01` | `10-Feb-2025 13:01:39` | Non-Consolidated | Verified (XBRL present) |

## Multi-Filing (Revision) Evidence from Live NSE
- **`ACC | 31-Dec-2024 | Consolidated`:** `seqNumber=1190839` (`28-Jan-2025 11:50:47`) followed by `seqNumber=1191885` (`31-Jan-2025 18:45:17`). Both have `reInd="N"`.
- **`ADANIENSOL | 31-Dec-2024 | Consolidated`:** `seqNumber=1190421` (`24-Jan-2025 15:05:53`) followed by `seqNumber=1192459` (`04-Feb-2025 19:27:12`). Both have `reInd="N"`.
- **Key finding:** NSE distinguishes revisions via distinct `seqNumber` + `broadCastDate`/`exchdisstime`, **not** `reInd`.
