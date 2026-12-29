# Phase 10.6 — Test Results

- `dart format lib test`: Pass (163 files formatted; 2 changed).
- `flutter analyze`: **No issues found!** (`5.0s`)
- `flutter test`: **130/130 passed!** (includes all Phase 0–10.5 tests plus `test/phase10_6_xbrl_batch_test.dart` verifying placeholder `/-` skipping, batch cap, `remainingCount`, failure isolation, revision-safe `ACC` persistence with `EXCHANGE_PUBLICATION_TS`, and `CancelToken` cancellation).
- `flutter build apk --debug`: **Succeeded** (`build\app\outputs\flutter-apk\app-debug.apk`, `39.3s`).
- `flutter build apk --release`: **Succeeded** (`build\app\outputs\flutter-apk\app-release.apk`, `60.7MB`, `89.9s`, debug-signed).
- **Android Device Walkthrough:** Pending reconnection (`I2405` wireless debug session disconnected prior to Phase 10.6).
