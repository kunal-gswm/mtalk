# MoneyTalks — Phase 6 Data Coverage & Limitations

- Current constituent lists are used where historical index membership is unavailable; explicitly labelled in coverage notes.
- Outlier-resistant medians are computed strictly within matching `(scope, periodType)` subsets.
- Missing metrics are excluded and counted in `missingObservations` (never treated as zero).
