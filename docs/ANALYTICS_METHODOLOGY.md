# MoneyTalks — Analytics Methodology

**Metric Version:** `v2.0`  
**Rotation Methodology Version:** `rrg_spread_v1`  
**Rounding:** 4 decimal places (`roundMetric(value, decimals: 4)`), except average volume (2 decimals).

> **Important Disclaimer:** All metrics, sector rotation quadrants, and market regimes are **descriptive** analyses of historical EOD observations. They do **not** predict future returns.

---

## 1. Trading-Session Lookback Conventions

All lookbacks operate strictly on chronologically sorted valid **trading sessions** (never calendar-day subtraction):

| Period | Label | Sessions (`n`) | Required Valid Rows (`n + 1`) |
| --- | --- | ---: | ---: |
| Daily | `1D` | 1 | 2 |
| Weekly | `1W` | 5 | 6 |
| Monthly | `1M` | 21 | 22 |
| Quarterly | `3M` | 63 | 64 |
| Half-Year | `6M` | 126 | 127 |
| Yearly | `1Y` | 252 | 253 |

- Missing prices are **never** treated as `0` and **never** forward-filled.
- Stale series (latest observation date ≠ `asOfDate`) return `AnalyticsValidity.missingData`.
- Insufficient observations return `AnalyticsValidity.insufficientHistory`.

---

## 2. Stock Metrics Formulas

### Returns
$$\text{Return}(n) = \left(\frac{\text{Close}_{t}}{\text{Close}_{t - n}} - 1\right) \times 100$$

### Simple Moving Averages (SMA 20, 50, 100, 200)
$$\text{SMA}(n) = \frac{1}{n} \sum_{i = t - n + 1}^{t} \text{Close}_i$$

### Relative Strength (NOT RSI)
$$\text{RS}(n) = \text{Instrument Return}(n) - \text{Benchmark Return}(n)$$
Calculated for `1M` (21), `3M` (63), and `6M` (126) sessions against Nifty 50 (and sector index when available).

### Volume Analytics
- **Average Volume (20D):** arithmetic mean of last 20 valid session volumes.
- **Volume Ratio (20D):** `Current Volume / Average Volume (20D)`. Returns `divisionByZero` (value `null`) when average volume is `0`.
- **Delivery % Average (20D):** arithmetic mean of **non-null** `deliverable_pct` values only. Missing delivery observations are excluded, never treated as `0`.

### Distance from 52-Week High
$$\text{Pct From 52W High} = \left(\frac{\text{Close}_t}{\max_{i \in [t-251, t]} \text{High}_i} - 1\right) \times 100$$

---

## 3. Market Breadth

Computed per universe (e.g. `NIFTY_500` or a sector) with explicit `DataCoverage` (`totalConstituents`, `validObservations`, `missingPrices`, `insufficientHistory`, `excludedInstruments`, `coveragePct`):

- **Advance %** = `(Advances / Valid 1D Observations) * 100`
- **Decline %** = `(Declines / Valid 1D Observations) * 100`
- **A/D Ratio** = `Advances / Declines` (`null` with explicit note when `Declines == 0`)
- **% Above SMA 20 / 50 / 200** — each carries its own `DataCoverage` breakdown.
- **New 52W Highs / Lows** — requires 252 valid sessions.

---

## 4. Sector Performance Methodology

`SectorPerformanceSnapshot.methodology` explicitly labels the calculation source:

1. `OFFICIAL_INDEX` — used whenever fresh official sector index history exists for `asOfDate`.
2. `EQUAL_WEIGHTED_CONSTITUENTS` — fallback equal-weighted mean of valid constituent returns when official sector index history is unavailable.
3. `MARKET_CAP_WEIGHTED_CONSTITUENTS` — reserved for future weighted ingestion.

One methodology is never silently labeled as another.

---

## 5. Sector Rotation (`rrg_spread_v1`)

Descriptive RRG-inspired relative-performance quadrant against Nifty 50:

- `rsSpreadPct = sectorReturn(63) - nifty50Return(63)`
- `priorSpreadPct = sectorReturn_prior(63) - nifty50Return_prior(63)` evaluated `21` sessions earlier
- `rsMomentumPct = rsSpreadPct - priorSpreadPct`
- Centered scores: `normalizedRs = 100 + rsSpreadPct`, `normalizedMomentum = 100 + rsMomentumPct`
- Minimum constituent coverage: `60%` (otherwise `insufficientData`).

| Condition | State |
| --- | --- |
| `rsSpread >= 0 && rsMomentum >= 0` | `Leading` |
| `rsSpread >= 0 && rsMomentum < 0` | `Weakening` |
| `rsSpread < 0 && rsMomentum < 0` | `Lagging` |
| `rsSpread < 0 && rsMomentum >= 0` | `Improving` |

---

## 6. Market Regime Rules (`v2.0`)

Transparent rule-based descriptive states:

- **Insufficient data:** missing `pctAboveSma50`.
- **Broad bullish participation:** index trend bullish (or unavailable) AND `pctAboveSma50 >= 60` AND `(pctAboveSma200 == null || >= 55)` AND `(sectorPositivePct == null || >= 60)` AND `(netNewHighs == null || >= 0)`.
- **Broad bearish participation:** index trend bearish (or unavailable) AND `pctAboveSma50 <= 35` AND `(pctAboveSma200 == null || <= 45)` AND `(sectorPositivePct == null || <= 40)` AND `(netNewHighs == null || <= 0)`.
- **Narrow bullish participation:** `nifty50AboveSma50 == true` AND `pctAboveSma50 < 50`.
- **Narrow bearish participation:** `nifty50AboveSma50 == false` AND `pctAboveSma50 >= 50`.
- **Mixed market:** all other valid combinations.

---

## 7. Corporate-Action & Schema v1 Limitations

- **Unadjusted prices:** Raw `daily_prices` are immutable. Until a verified split/bonus adjustment pipeline is added, all returns are marked `isUnadjusted = true`, and windows containing known `corporate_actions.ex_date` entries are flagged with `AnalyticsValidity.affectedByCorporateAction`.
- **Schema v1 mapping notes (no breaking migration required in Phase 2):**
  - `stock_metrics` persists `return1d/1w/1m/3m/6m/1y`, `relative_strength_score` (`RS_3M_VS_NIFTY`), `dma20/50/200`, `volume_ratio_20d`, `delivery_pct_avg_20d`, and `pct_from_52w_high`.
  - Richer in-memory fields (`sma100`, `rsVsNifty50[1M/6M]`, `rsVsSector`, `coverage`, `rotationState`, `marketRegimeState`, `corporateActionDates`) are returned directly by `AnalyticsRunResult`. If persistent storage of these fields is required for Phase 3 dashboards, add a versioned v2 migration then.
