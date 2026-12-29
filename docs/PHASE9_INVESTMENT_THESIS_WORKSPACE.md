# Phase 9 — Investment Thesis Workspace

Implemented in `lib/data/repositories/investment_thesis_repository.dart` backed by `investment_theses` and `thesis_updates` (Drift `v3`).

- Structured lifecycle statuses: `Researching`, `Active`, `Under Review`, `Invalidated`, `Archived`.
- Every thesis creation and status transition automatically appends a chronological entry to `thesis_updates`.
- Supports free-text search across symbol, company name, title, and summary, plus status filtering and transactional delete.
