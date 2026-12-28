# Check published price history

Run from `app` with the ignored config from Step 6:

```powershell
flutter test --reporter expanded
flutter run -d chrome --web-port=8080 --dart-define-from-file=.env.home.json
```

1. Open Home. Check that the current price appears independently of the
   one-week sparkline. Select each metal and open **Price history**.
2. Switch between **1 Week** and **1 Month**. These are the last 7 and 30
   calendar days including today in IST. Compare the chart with
   `public.metal_price_history` for the selected metal.
3. The chart uses the latest stored observation on each recorded IST day.
   Empty ranges show no plot. One recorded day shows a single point without
   a trend. Missing days stay blank. Coverage includes weekends and holidays
   in the calendar-day denominator.
4. For gold, tap the purity chips and check that the same observed dates are
   shown with the chosen purity. History shows published rates before any
   saved jeweller markup. The high, low and change describe the displayed
   observations, so a sparse chart does not claim full-range statistics.
5. Block the Supabase request and switch ranges to check the history error
   and Retry state. The Home rate can still use its last valid local cache.

Step 8 reads the existing history table with the publishable key. It needs
no migration, schedule change or provider request.
