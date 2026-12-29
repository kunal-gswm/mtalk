# MoneyTalks — Product Specification

**Version:** 0.1.0 (Phase 0 Foundation)  
**Platform:** Android only  
**Framework:** Flutter + Dart  
**Storage:** Local SQLite (Drift)  
**Market:** Indian Equities (NSE/BSE)  
**Universe:** Nifty 500 + major sector indices  
**Frequency:** End-of-Day (EOD)  
**Usage:** Personal research & market intelligence (NOT a trading app)

---

## 1. Core Questions MoneyTalks Answers

1. **What is happening in the Indian market?** (Breadth, index trend, volatility, leadership, macro context)
2. **Which sectors are gaining or losing strength?** (Relative strength, momentum, breadth by sector)
3. **Which industries are driving market movements?** (Sub-sector contribution and rotation)
4. **Which companies are benefiting?** (Stock leadership, delivery/volume shifts, fundamentals)
5. **What new information could change an investment thesis?** (Corporate actions, filings, earnings periods, news linked to holdings)

---

## 2. Explicit Non-Goals

- Order placement, broker execution, or intraday trading.
- Real-time tick/WebSocket streaming.
- Paid market-data APIs or mandatory cloud backends.
- Multi-user social features or redistribution of exchange data.
- Fabricated or mock market prices persisted into production tables.

---

## 3. Navigation Structure

Five primary top-level destinations:

1. **Market** — Broad Indian market pulse, major indices, breadth, and sync status.
2. **Sectors** — Sector & industry rotation, relative strength, and leaderboards.
3. **Discover** — Screening and discovery across Nifty 500.
4. **News** — Financial news RSS feed and corporate announcements/events.
5. **Saved** — Watchlists and personal research notes.

Secondary routes (planned in later phases):

- **Company Detail** — Price history, classification, fundamentals, events, notes.
- **Settings** — Sync schedule, data source toggles, database info, cache management.

---

## 4. Offline-First & Reliability Requirements

- Internet is required only for EOD synchronization.
- All previously synced data remains readable offline from SQLite.
- Missing data displays clear empty states with last-sync metadata — never silent fake numbers.
- Background sync runs politely via Android `WorkManager` with network constraints.

---

## 5. Visual Identity

- Dark grey neomorphic surface language:
  - Background: `#292A2E`
  - Elevated surface: `#32343A`
  - Secondary / recessed surface: `#25262A`
  - Primary text: `#F0F0F0`
  - Secondary text: `#A5A7B0`
  - Accent (muted violet): `#A49AC7`
  - Positive: `#72B99B`
  - Negative: `#D98585`
- Restrained inset/outset shadows, generous breathing room, crisp numeric legibility.
- Avoid neon colors, glassmorphism, heavy gradients, excessive shadows, and cluttered dashboards.
