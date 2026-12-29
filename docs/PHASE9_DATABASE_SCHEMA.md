# Phase 9 — Database Schema (`v3`)

Drift schema migrated non-destructively from `v2` (24 tables) to `v3` (30 tables).

## New Tables (`lib/core/database/tables/phase9_tables.dart`)

1. `saved_screening_strategies` — name (unique), description, universeType, universeRef, logicOperator (`AND`/`OR`), conditionsJson, sortField, sortDescending, timestamps.
2. `investment_theses` — instrumentId FK, title, summary, status (`RESEARCHING`, `ACTIVE`, `UNDER_REVIEW`, `INVALIDATED`, `ARCHIVED`), keyDrivers, keyRisks, invalidationCriteria, nextReviewDate, timestamps.
3. `thesis_updates` — thesisId FK, updateType (`NOTE`, `STATUS_CHANGE`, `FILING`, `PRICE_REVIEW`), previousStatus, newStatus, content, asOfDate, createdAt.
4. `research_portfolios` — name (unique), description, baseCurrency (`INR`), timestamps.
5. `portfolio_positions` — unique `(portfolioId, instrumentId)`, quantity, avgPurchasePrice, investedValue, notes, updatedAt.
6. `portfolio_transactions` — portfolioId FK, instrumentId FK, transactionType (`BUY`/`SELL`), tradeDate, quantity, price, fees, notes, createdAt.
