# Phase 9 — Advanced Screener Methodology

Implemented in:
- `lib/domain/services/screener/screener_models.dart`
- `lib/domain/services/screener/screener_engine.dart`
- `lib/data/repositories/screener_repository.dart` (`screenAdvanced`)
- `lib/data/repositories/screening_strategy_repository.dart`

## Capabilities
- Typed metric enum across **Valuation**, **Financial Quality**, **Growth**, **Market**, and **Ownership** categories.
- Universe selection: `ALL_EQUITIES`, `INDEX`, `SECTOR`, `INDUSTRY`, `WATCHLIST`, `CUSTOM`.
- Multi-condition `AND` / `OR` evaluation with `min` / `max` bounds and explicit validation (`min <= max`).
- Missing disclosures are **excluded by default** (`includeMissing = false`) and never treated as zero.
- Sorting places missing values last regardless of sort direction.
- Deterministic pagination (`page`, `pageSize`, `totalMatches`, `totalEvaluated`, `hasMore`).
- Saved screening strategies persisted in `saved_screening_strategies` with JSON-encoded conditions and full CRUD + duplicate support.
