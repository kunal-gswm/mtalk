# Phase 9 — Portfolio Research Methodology

Implemented in `lib/data/repositories/portfolio_research_repository.dart` and `lib/features/watchlist/presentation/portfolio_research_screen.dart` (`/portfolio`).

- Manual local tracking only (zero broker integration).
- Weighted-average purchase price and invested value are deterministically recomputed from chronological `BUY`/`SELL` entries in `portfolio_transactions`.
- EOD market value, unrealized P&L, and return % use the latest stored `daily_prices.close`.
- Missing prices are reported explicitly as warnings; portfolio-level market value and P&L are marked incomplete rather than substituting zero.
- Computes company weight %, sector allocation %, industry allocation %, and flags single-position concentration ≥ 30%.
