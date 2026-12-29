# Phase 9.5 — Known Limitations

1. **Placeholder XBRL URLs:** 18 of 3,816 live NSE quarterly rows contain `https://nsearchives.nseindia.in/corporate/xbrl/-` (no XML document attached).
2. **`reInd` Meaning:** Live inspection proved `reInd` is taxonomy type (`N` = Ind-AS, `F` = NBFC Ind-AS), not a revision flag. Revisions must be identified via distinct `seqNumber` and `broadCastDate` on the same `(symbol, toDate, consolidated)`.
3. **Android Device Runtime:** No physical Android device or emulator attached; WorkManager execution and on-device rendering remain unverified.
