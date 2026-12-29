# Phase 10.6 — Revision Persistence Report

- `Phase4DataRepository.saveFinancialStatement` now accepts and persists `filingDate`, `publicationTimestamp`, `sourceAnnouncementId`, `sourceUrl`, `revisionIdentifier`, and `availabilityDateConfidence`, and includes `revisionIdentifier` in its duplicate lookup query.
- Verified with `ACC` Q3 FY25 real pair (`1190839`: `₹5,207.29 Cr`, `1191885`: `₹5,927.38 Cr`): both persist as independent `financial_periods` rows with distinct `financial_line_items` and exact `EXCHANGE_PUBLICATION_TS` confidence.
