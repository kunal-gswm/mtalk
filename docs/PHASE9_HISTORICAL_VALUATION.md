# Phase 9 — Historical Valuation Methodology

Implemented in `lib/domain/services/company_intelligence/historical_valuation_service.dart`.

- Strictly **point-in-time** with zero look-ahead bias: for each `tradeDate`, only financial filings with `effectiveAvailableDate <= tradeDate` and matching `FinancialScope` are eligible.
- Computes P/E, P/B, and P/S where positive denominators exist.
- Exposes `observationCount`, `current`, `min`, `p25`, `median`, `p75`, `max`, and `currentPercentile`.
