# Phase 10.2 — CI/CD Report

- **Repository:** `https://github.com/kunal-gswm/mtalk`
- **Workflow:** `.github/workflows/android-build.yml`
- **Triggers:** Push to `main`, Pull Request targeting `main`, manual `workflow_dispatch`.
- **Pipeline Stages (fail-fast order):**
  1. `dart format --output=none --set-exit-if-changed lib test`
  2. `flutter analyze`
  3. `flutter test`
  4. `flutter build apk --debug`
  5. `flutter build apk --release`
- **Artifacts:** `moneytalks-debug-apk` and `moneytalks-release-apk` (30-day retention).
- **Signing:** Debug APK uses standard debug signing. Release APK is currently **debug-signed** (no production keystore/secrets committed); clearly labeled as not production-signed.
