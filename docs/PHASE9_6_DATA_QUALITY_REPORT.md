# Phase 9.6 — Data Quality Report

- **Exact accounting cross-checks (`PBT - Tax == PAT`):** 6 of 12 live filings matched to the exact Rupee (`SCHAEFFLER`, `5PAISA`, `3PLAND`, `360ONE`, `3MINDIA`, `AAATECH`).
- **Expected GAAP presentation differences:** Consolidated groups with associates, discontinued operations, or minority interest (`ACC`, `ADANIENSOL`, `20MICRONS`, `63MOONS`) show non-zero differences — preserved without forcing balances.
- **Negative earnings & tax credits:** `63MOONS` (`PBT = -28.13 Cr`, `Tax = -1.82 Cr`, `PAT = -23.20 Cr`, `EPS = -3.62`) and `ADANIENSOL` (`Tax = -66.07 Cr`) preserved accurately.
- **Zero-value edge cases:** `3PLAND` and `AAATECH` legitimately report `FinanceCosts = 0.00`.
