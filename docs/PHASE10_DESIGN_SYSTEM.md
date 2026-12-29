# Phase 10 — Design System

## Tokens (`lib/core/theme/app_tokens.dart`)
- **Spacing:** `spaceXs=4`, `spaceSm=8`, `spaceMd=12`, `spaceLg=16`, `spaceXl=20`, `spaceXxl=24`.
- **Radii:** `radiusSm=8`, `radiusMd=10`, `radiusLg=12`, `radiusXl=14`.
- **Icons:** `iconSm=14`, `iconMd=18`, `iconLg=20`.
- **Tabular Numerals:** `AppTokens.tabularFigures` (`FontFeature.tabularFigures()`).

## Colour Palette (`lib/core/theme/app_colors.dart`)
- Background `#292A2E`, Elevated `#32343A`, Recessed `#25262A`, Primary text `#F0F0F0`, Secondary `#A5A7B0`, Accent `#A49AC7`, Positive `#72B99B`, Negative `#D98585`.

## Centralized Component Themes (`lib/core/theme/app_theme.dart`)
- `dialogTheme`, `inputDecorationTheme`, `chipTheme`, `snackBarTheme`, `dataTableTheme`, `bottomSheetTheme`.

## Shared Components (`lib/shared/components/financial_ui_components.dart`)
- Existing: `FinanceFormat`, `MetricValueText`, `StatusPill`, `MetricInfoButton`, `StateMessageCard`.
- Added in Phase 10: `SectionHeader`, `MetricRow`, `SkeletonCard`.
