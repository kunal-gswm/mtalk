# Phase 10.3 — Known Limitations

1. **On-Device Frame Timing:** 60/120 fps smoothness and real Android cold-start visual handoff between native splash and Flutter splash remain **unverified** (no device/AVD attached).
2. **Chart Reveal Animations:** Existing `fl_chart` widgets keep conservative transitions to avoid distorting financial data interpretation.
