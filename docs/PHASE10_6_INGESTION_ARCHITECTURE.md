# Phase 10.6 — Ingestion Architecture

`NSE Financial Results API → Filing metadata validation → XbrlBatchIngestionService (bounded max 5/batch, skips '/-', CancelToken support) → XbrlExtractorAdapter (SHA-256 cache + XML parse + normalize) → Phase4DataRepository.saveFinancialStatement (Drift v5 revision-safe provenance)`

- Zero new tables added (Drift remains `v5`, 30 tables).
- Reuses existing adapters, parsers, normalizers, and repositories with zero duplication.
