# MoneyTalks — Phase 5 Company Intelligence Architecture

- **Domain (`lib/domain/services/company_intelligence/`):** Pure-Dart, Flutter-free engines (`CompanyFinancialAnalyzer`, `CompanyValuationEngine`, `CompanyResearchSummaryService`, `CompanyDataQualityService`) reusing `FundamentalRatiosCalculator`.
- **Repository (`lib/data/repositories/company_intelligence_repository.dart`):** Aggregates `instruments`, `daily_prices`, `financial_periods`, `financial_line_items`, `corporate_events`, `news_articles`, `news_entities`, `sectors`, `industries`, and local `research_notes` CRUD.
- **State (`lib/features/company/providers/company_providers.dart`):** Riverpod `companyWorkspaceProvider`.
- **UI (`lib/features/company/presentation/company_detail_screen.dart`):** Full 9-section grey neomorphic Company Research Workspace with local Research Notes CRUD.
