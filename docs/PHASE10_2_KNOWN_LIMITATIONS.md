# Phase 10.2 — Known Limitations

1. **Release Signing:** `android/app/build.gradle.kts` uses debug signing for release builds until a production keystore is configured via GitHub Actions Secrets. The release APK is **not** production-signed.
2. **WorkManager Startup Initialization:** `EodSyncScheduler` is tested statically; on-device `Workmanager().initialize(...)` background execution remains unverified without an attached Android device.
3. **Physical Device Verification:** No Android device or emulator is attached in this environment to confirm live on-device rendering and NSE fetches inside the installed APK.
4. **Trademark / Domain Check:** Retaining `MoneyTalks` avoids unverified trademark claims; external clearance should precede any public Play Store release.
