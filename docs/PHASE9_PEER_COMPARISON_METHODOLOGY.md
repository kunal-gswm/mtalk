# Phase 9 — Peer Comparison Methodology

Implemented in `lib/domain/services/company_intelligence/peer_comparison_service.dart` and `lib/features/company/presentation/peer_comparison_screen.dart` (`/compare`).

- Supports comparing **2–6** equities side by side.
- Enforces explicit compatibility warnings if selected companies have mixed `scope` (`standalone`/`consolidated`), `periodType`, `unit`, or `currency`.
- Computes per-metric median and highlights the metric leader according to `higherIsBetter` (e.g., higher ROE/margin vs lower Debt/Equity or P/E) without generating buy/sell advice.
- Missing metrics are rendered as `—` and excluded from leader/median calculations.
