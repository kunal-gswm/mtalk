# MoneyTalks — Phase 7.1 Adjusted Price Validation

- **Split factor:** `newFaceValue / oldFaceValue`
- **Bonus factor:** `heldShares / (heldShares + bonusShares)`
- **Cash-dividend factor (total return):** `(prevClose - cashDividendPerShare) / prevClose` (returns `null` if dividend < 0 or ≥ `prevClose`).
- `includeDividends: false` produces `SPLIT_BONUS_ADJUSTED`; `includeDividends: true` produces `TOTAL_RETURN_ADJUSTED`. Raw OHLCV is never mutated.
