# MoneyTalks — Phase 7 Valuation Methodology

- **Market Cap:** `Share Price × Shares Outstanding` (derived issued shares `paidUpCapital / faceValue` explicitly flagged `isDerived = true`).
- **TTM:** requires **exactly 4** compatible non-null quarterly periods.
- **FCF Yield (%):** `(FCF / Market Cap) * 100`.
- **Staleness / missing inputs:** return `null`, never `0`.
