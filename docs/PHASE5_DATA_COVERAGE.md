# MoneyTalks — Phase 5 Data Coverage & Limitations

- Statuses: `COMPLETE` (≥200 EOD price sessions & ≥4 normalized financial periods), `PARTIAL`, `STALE` (>7 days since latest EOD price), `UNAVAILABLE`.
- Single-quarter periods (`Q1`–`Q4`) never auto-annualize into P/E, P/S, or EV/EBITDA.
- Standalone and consolidated financials are never mixed during growth or ratio calculations.
- Share count (`sharesOutstandingCrore`) and annual dividend per share are not yet ingested automatically; Market Cap / P/B / P/S / EV/EBITDA / Dividend Yield display `—` until supplied.
