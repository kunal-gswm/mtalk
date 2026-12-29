# MoneyTalks — Phase 7 Corporate Actions & Adjusted Prices

- **Raw OHLCV is immutable** (`daily_prices` never overwritten).
- Split factor = `newFaceValue / oldFaceValue`; Bonus factor = `held / (held + bonus)`.
- Deduplicated by `actionId` so no corporate action is double-applied.
- Price types strictly separated: `RAW`, `SPLIT_BONUS_ADJUSTED`, `TOTAL_RETURN_ADJUSTED`.
