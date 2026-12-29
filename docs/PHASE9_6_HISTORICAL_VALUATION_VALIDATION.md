# Phase 9.6 — Historical Valuation Validation

- Strict `effectiveAvailableDate <= tradeDate` rule preserved across all valuation services.
- Verified with `ACC` Q3 FY25: before `2025-01-31`, no consumer sees the revised ₹5,927.38 Cr revenue figure.
- Non-positive denominators (e.g., `63MOONS` `EPS = -3.62`) remain strictly excluded (`P/E = null`).
- Historical share counts remain point-in-time gated by `share_capital_history.filingDate <= asOfDate`; issued shares are never substituted for outstanding shares.
