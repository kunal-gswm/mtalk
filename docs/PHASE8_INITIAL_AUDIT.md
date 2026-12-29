# MoneyTalks — Phase 8 Initial Audit

**Date:** 2026-12-29  
**Schema Version:** Drift `v2` (24 tables, unchanged)

| Tab / Screen | Pre-Phase 8 State | Phase 8 Action |
| --- | --- | --- |
| `Market` (`/market`) | Functional (Phase 3) | Preserve & reuse |
| `Sectors` (`/sectors` + `/sectors/:id`) | Functional (Phase 3) | Preserve & reuse |
| `Company` (`/company/:symbol`) | Functional 9-section workspace (Phase 5) | Preserve & link from Screener & Saved |
| `Discover` (`/discover`) | Phase 0 placeholder | **Implement functional SQLite-backed Stock Screener** |
| `News` (`/news`) | Phase 0 placeholder | **Implement functional News & Official Exchange Disclosures feed** |
| `Saved` (`/saved`) | Phase 0 placeholder | **Implement functional Watchlists CRUD & Research Notes search** |
