# Phase 10.6 — Data Quality Report

- `XbrlBatchItemStatus` explicitly distinguishes `success`, `partial`, `failed`, and `skipped`.
- Partial concept coverage (`unmappedConcepts.isNotEmpty`) is never reported as full `success`.
- Missing values remain `null` and never become zero.
