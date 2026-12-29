# Phase 10.7 — Source-to-Screen Validation

Pipeline verified across automated tests:
`NSE metadata → XbrlBatchIngestionService (cursor-backed) → XbrlExtractorAdapter → Phase4DataRepository.saveFinancialStatement (Drift v5) → CompanyIntelligenceRepository / ScreenerRepository`.
- Unsupported screener metrics (`revenueCagr3y`, `revenueCagr5y`, `dividendYield`, `evToEbit`, `rsSector`) remain explicitly `null`.
- Unverified filing dates remain strictly excluded from point-in-time historical valuation.
