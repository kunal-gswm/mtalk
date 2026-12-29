# Phase 9.4 — Point-in-Time Methodology

Implemented in `lib/domain/services/company_intelligence/point_in_time_financial_service.dart` (pure Dart, zero UI dependencies).

## Invariants
1. Only filings with `availabilityDateConfidence.isVerified == true` and non-null `effectiveAvailableDate <= asOfDate` participate.
2. `periodEnd` is never substituted for an unknown availability date.
3. Revised filings become eligible only from their own verified availability date.
4. `STANDALONE` and `CONSOLIDATED` scopes remain strictly separated.
5. `periodType`, `currency`, and `unit` are preserved without silent mixing.
6. Share capital selection enforces `filingDate <= asOfDate` and separates issued vs outstanding shares.
