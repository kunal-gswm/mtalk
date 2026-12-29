# Phase 10.2 — APK Reliability Report

## Root Cause Found
**`android/app/src/main/AndroidManifest.xml` was missing `<uses-permission android:name="android.permission.INTERNET" />` and `<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />`.**

- In Flutter, `debug` and `profile` manifests inject `INTERNET` automatically, so debug builds worked on emulators/desktop tests.
- The **release APK (`app-release.apk`)** had **zero internet permission**, causing Android to block every outbound HTTPS request to NSE and RSS feeds immediately upon launch.
- Additional issues fixed:
  - Updated `android:label` from `money_talks` to `MoneyTalks`.
  - Added `android:usesCleartextTraffic="false"` (HTTPS-only).
  - Replaced default white launch splash (`@android:color/white`) with `#292A2E`.
  - Added `DataErrorDiagnostic` (`lib/core/errors/data_error_diagnostic.dart`) to translate `SocketException`, `TimeoutException`, `DioException` (403/429/5xx), and SQLite errors into safe, actionable user-facing messages without leaking raw stack traces.
  - Wired `DataErrorDiagnostic` into `MarketScreen`.
  - Added regression test `test/phase10_2_reliability_test.dart`.

## Device Runtime Status
- Static manifest inspection, automated regression tests, and debug + release APK builds verified locally.
- **Physical Android device runtime:** Unverified (no device/AVD attached in this environment).
