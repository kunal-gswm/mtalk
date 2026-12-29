# Phase 10.4 — Known Limitations

1. **Background Isolate Sync Body:** `moneyTalksCallbackDispatcher` is safely registered with `@pragma('vm:entry-point')` and guarded against crashes; full headless DB+adapter invocation inside the background isolate should be wired and verified on-device across Doze/battery-optimization cycles.
2. **Financial Results / Shareholding / Corporate Actions Persistence:** The Settings triggers fetch and parse real NSE payloads and record sync logs honestly; full XBRL-to-`financial_periods` batch persistence remains scoped to the existing `XbrlExtractorAdapter` pipeline.
3. **Android WorkManager Timing:** Scheduling is inexact per Android OS policy.
