# Phase 9.3 — Performance Report

## Observed Query Patterns
- `ScreenerRepository.screenAdvanced`: Performs per-equity lookups (`daily_prices limit 2`, `stock_metrics limit 1`, `shareholding_periods limit 2`, `financial_periods`, `share_capital_history limit 1`). For personal Nifty 500 local SQLite usage this runs in tens of milliseconds on desktop/unit tests, though it represents a documented **N+1 pattern** if scaled to thousands of equities with large histories.
- `CompanyIntelligenceRepository.loadWorkspace`: Queries a single company's indexed rows (`idx_daily_prices_instrument_date`, `idx_financial_periods_instrument`, `idx_financial_line_items_period`) — well-bounded.
- `PortfolioResearchRepository.loadPortfolios`: Single ledger scan ordered by `(tradeDate, id)` per portfolio — well-bounded for personal portfolios.
- No speculative rewrites performed; existing indexes on `instruments`, `daily_prices`, `financial_periods`, `financial_line_items`, `shareholding_periods`, `portfolio_transactions`, and `investment_theses` cover primary access paths.
