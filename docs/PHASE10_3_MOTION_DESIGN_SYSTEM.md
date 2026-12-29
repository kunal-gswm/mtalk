# Phase 10.3 — Motion Design System

Centralized in `lib/core/theme/app_motion.dart` using built-in Flutter APIs (zero third-party animation packages):
- **Tokens:** `micro` (`120 ms`), `standard` (`220 ms`), `contentReveal` (`300 ms`), `complex` (`420 ms`), `splashTotal` (`760 ms`).
- **Curves:** `Curves.easeOutCubic`, `Curves.easeInOutCubic`, `Curves.easeOut`.
- **Reduced Motion:** `AppMotion.effectiveDuration` automatically returns `Duration.zero` when `MediaQuery.disableAnimations == true`.
- **Reusable Widgets:** `PressScaleFeedback`, `AnimatedMetricText`, `AppMotion.fadeSlidePage`.
