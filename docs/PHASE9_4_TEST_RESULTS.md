# Phase 9.4 — Test Results

- `dart format lib test`: Pass (150 files formatted; 1 changed).
- `flutter analyze`: **No issues found!** (`6.3s`)
- `flutter test`: **112/112 passed!** (includes all Phase 0–9.3 tests plus 4 new tests in `test/phase9_4_provenance_test.dart`, and updated `v2 → v4` upgrade path in `test/phase9_1_audit_test.dart`).
- `flutter build apk --debug`: **Succeeded** (`build\app\outputs\flutter-apk\app-debug.apk`, `25.0s`).

## Verification Classification
- **Unit & Integration:** Verified (`PointInTimeFinancialService`, revision gating, share-capital gating, `v3 → v4` file-backed migration preserving `NULL` legacy filing dates).
- **Live 10-Company NSE Reconciliation:** Not executed in this offline automated run (marked **unverified** in `PHASE9_4_NSE_RECONCILIATION_REPORT.md`).
- **Android Device Runtime:** **Unverified** (no physical device or AVD attached).
