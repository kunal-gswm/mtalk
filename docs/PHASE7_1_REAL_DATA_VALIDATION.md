# MoneyTalks — Phase 7.1 Real-Data Validation

**Verification Date:** 2026-12-29

- **Live Cash Dividend record verified:** `CANFINHOME` (`INE477A01012`) — Interim Dividend `Rs 8.50 Per Share`, `exDate: 29-Dec-2026`, `recDate: 29-Dec-2026`, `faceVal: 2` (`https://www.nseindia.com/api/corporates-corporateActions?index=equities`, HTTP 200).
- **Live Shareholding record verified:** `SUPREMEINF` (`INE550H01011`) — `30-SEP-2026`, `pr_and_prgrp: 46.95%`, `public_val: 53.05%`, `employeeTrusts: 0%`, sum = `100.00%`, `recordId: 216496`, `revisedData: N` (`https://www.nseindia.com/api/corporate-share-holdings-master?index=equities`, HTTP 200, 2,383 rows).
- **Note:** Automated tests run offline against fixtures modeled directly from these verified payloads.
