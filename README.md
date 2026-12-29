<p align="center">
  <img src="assets/branding/wordmark_dark.svg" alt="MoneyTalks — Indian Equity Research" width="520" />
</p>

<p align="center">
  <a href="https://github.com/kunal-gswm/mtalk/actions/workflows/android-build.yml">
    <img src="https://github.com/kunal-gswm/mtalk/actions/workflows/android-build.yml/badge.svg" alt="Android Build & Verify" />
  </a>
  <img src="https://img.shields.io/badge/Flutter-3.38.1-02569B?logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/Database-Drift%20SQLite%20v5-A49AC7" alt="Drift SQLite v5" />
  <img src="https://img.shields.io/badge/Platform-Android-72B99B?logo=android&logoColor=white" alt="Android" />
</p>

**MoneyTalks** is an offline-first, personal Indian equity research and market intelligence workstation for Android. Built with **Flutter**, **Riverpod**, **GoRouter**, **Drift + SQLite (schema v5, 30 tables)**, **Dio**, and **fl_chart** — with zero paid APIs, zero hosted backends, and zero broker integrations.

---

## Key Capabilities

- **Market Intelligence (`/market`):** Official NSE index snapshots, breadth diagnostics (advances/declines, DMA participation, 52W highs/lows), descriptive market regime classification, and data freshness indicators.
- **Sector Intelligence (`/sectors`):** Sortable sector leaderboard, RRG-inspired rotation chart, and constituent-level drill-down.
- **Advanced Screener (`/discover`):** Multi-condition `AND`/`OR` screening across market, quality, growth, valuation, and shareholding metrics with saved strategies persisted locally.
- **Company Research Workspace (`/company/:symbol`):** Overview, financials, balance sheet & cash flow, strict point-in-time historical valuation (`effectiveAvailableDate <= tradeDate`), peer comparison (`/compare`), events, news, and research notes.
- **News & Disclosures (`/news`):** Visually distinct official exchange disclosures vs RSS market news.
- **Watchlists, Theses & Portfolios (`/saved`, `/portfolio`):** Local watchlists, structured investment thesis lifecycle with chronological update history, and manual portfolio research with weighted-average cost basis, realized/unrealized P&L, and fee tracking.

---

## Data Integrity Principles

- **Zero fabricated data:** Missing disclosures remain `null` and render as `—`.
- **Revision-safe persistence:** `financial_periods` preserves coexisting revisions keyed by `(instrumentId, periodEnd, periodType, scope, source, revisionIdentifier)`.
- **No look-ahead bias:** `PointInTimeFinancialService` strictly enforces verified filing availability dates and never substitutes `periodEnd` for publication date.
- **Official public sources only:** No CAPTCHA, authentication, or anti-bot bypasses.

---

## Architecture

```text
lib/
├── core/        # Theme tokens, Drift v5 database, Dio networking, error diagnostics, routing
├── data/        # NSE/XBRL/RSS adapters, SHA-256 response cache, Drift repositories
├── domain/      # Analytics calculators, screener engine, peer/valuation/PIT services
├── features/    # Market, Sectors, Discover, News, Saved, Company, Settings
└── shared/      # Neomorphic surfaces, financial UI components, 5-tab navigation shell
```

---

## Local Verification & Build

```bash
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build apk --debug
flutter build apk --release
```

Pre-built **debug** and **release** APK artifacts are produced automatically on every push to `main` via [GitHub Actions](https://github.com/kunal-gswm/mtalk/actions).

> **Note:** Release APKs built by CI are currently debug-signed for personal installation until a production keystore is configured via repository secrets.

---

## Documentation

Phase audits, financial methodologies, live NSE reconciliation evidence, and known limitations are maintained in [`docs/`](docs/).
