# Phase 9.5 — Test Results

## Automated Software Verification
- `dart format lib test`: Pass (151 files formatted; 1 changed).
- `flutter analyze`: **No issues found!** (`4.8s`)
- `flutter test`: **115/115 passed!** (includes all Phase 0–9.4 tests plus 3 new tests in `test/phase9_5_revision_persistence_test.dart`: file-backed `v4 → v5` rebuild preserving row IDs & FK links, coexisting revisions + duplicate rejection, non-lexicographic timestamp ordering, and same-day tie ambiguity).
- `flutter build apk --debug`: **Succeeded** (`build\app\outputs\flutter-apk\app-debug.apk`, `25.3s`).

## Independent Live Exchange Verification (Reported Separately)
- Live HTTP 200 verification against official NSE endpoints (`period=Quarterly`: 3,816 rows, 3,798 valid XBRL URLs, 122 multi-filing groups; `period=Annual`: 29 rows) documented in `PHASE9_5_NSE_LIVE_RECONCILIATION.md`.
- **Android Device Runtime:** **Unverified** (no physical device or AVD attached).
