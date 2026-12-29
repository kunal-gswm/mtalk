# Phase 9 — Financial Quality Methodology

Implemented in `lib/domain/services/company_intelligence/financial_quality_service.dart`.

Evaluates five deterministic pillars without black-box scores or investment advice:
1. **Profitability** (Operating Margin, Net Profit Margin)
2. **Growth** (Revenue Growth, PAT Growth)
3. **Balance Sheet** (Debt/Equity, Net Debt)
4. **Cash Flow** (Operating Cash Flow, OCF/PAT)
5. **Capital Efficiency** (ROE, ROCE)

Each pillar reports `STRONG`, `ADEQUATE`, `WEAK`, or `INSUFFICIENT_DATA` along with exact `evidence` strings, `missingMetrics`, and overall `dataCoveragePct`.
