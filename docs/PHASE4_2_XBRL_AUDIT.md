# MoneyTalks — Phase 4.2 XBRL Audit

**Date:** 2026-12-29  
**Baseline:** Phases 0–4.1 complete; Drift schema `v1`.

- **Previous gap:** `NseFinancialResultsAdapter` captured filing metadata and `xbrlUrl` but did not download or parse the XML instance documents.
- **Schema readiness:** `financial_periods` and `financial_line_items` already support explicit `period_type`, `scope` (`STANDALONE`/`CONSOLIDATED`), `currency`, `unit`, `is_audited`, `source`, and `fetched_at`. Zero breaking schema migration required for Phase 4.2.
- **Implementation:** Added `package:xml` (`6.6.1`) and built a proper DOM-based parser (`XbrlParser`), concept registry (`XbrlConceptRegistry`), accounting validator (`XbrlFinancialValidator`), unit/context normalizer (`XbrlNormalizer`), and end-to-end adapter (`XbrlExtractorAdapter`).
