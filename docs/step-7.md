# Test markup, calculator and freshness

Use the ignored hosted config from Step 6 and run from `app`:

```powershell
flutter test --reporter expanded
flutter run -d chrome --web-port=8080 --dart-define-from-file=.env.home.json
```

1. On Home, open **Local jeweller markup**. Set a flat ₹/g value for Gold,
   then a percentage for Silver. Switch metals and restart at the same
   browser origin to check that each value persists independently.
2. Open **Calculator**. With markup enabled, 2 grams costs twice the rate
   shown under **Rate with markup**. Switch to **Rupees → Grams** and enter
   that amount to get about 2 g. Turn markup off and repeat using the source
   rate. Changing gold purity applies the markup after the purity conversion.
3. Clear a saved markup in its editor. Check that the other metals retain
   their values. You can calculate from the saved published batch offline.

Home warns 15 minutes after an expected check if the backend's last check
still predates that slot. The default slots are 12:15 and 17:15 IST on
weekdays. An already missed check can stay visible during a closure, but the
closure creates no new missed check. A change that rounds to zero paise
shows **No change**.

The holiday calendar uses the [IBJA 2026 holiday list](https://www.ibjarates.com/pdf/List-of-Holidays/List-of-Holidays-2026.pdf)
and the [MCX 2027 morning-session closures](https://www.mcxindia.com/docs/default-source/circulars/english/2026/december/circular-719-2026.pdf)
under IBJA's exchange-holiday rule. Add later or exceptional closures with
`IBJA_HOLIDAYS`, a comma-separated list of IST dates (`YYYY-MM-DD`) in
`.env.home.json`. Update the calendar for later years. If the hosted Cron
times differ from the defaults, set `PRICE_CHECK_AM_IST` and
`PRICE_CHECK_PM_IST` to matching `HH:mm` values in that file and rebuild.
