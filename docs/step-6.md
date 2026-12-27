# Run Home against hosted Supabase

From the repository root, copy `app/.env.example` to
`app/.env.home.json`. The template already contains the hosted project URL.
In the copied file, replace the placeholder with the project's
`sb_publishable_…` key from **Supabase → Settings → API Keys**. The copied
file is Git-ignored. The client accepts only a publishable key.

```powershell
if (-not (Test-Path app/.env.home.json)) {
    Copy-Item app/.env.example app/.env.home.json
}
git check-ignore -v -- app/.env.home.json
# Edit app/.env.home.json before continuing.
cd app
flutter pub get
flutter test --reporter expanded
flutter run -d chrome --web-port=8080 --dart-define-from-file=.env.home.json
```

Use a fixed port when checking browser caching because browser storage is
scoped to the origin. For Android, select your configured device in place of
`chrome` and omit the web port.

1. Open Home. Confirm Gold starts at 22K. Compare 24K Gold, Silver, and Platinum
   to the three entries in `public.metal_prices_latest`. Check that Gold and
   Silver show IBJA and Platinum shows Spot.
2. Confirm the “Last checked” label matches each row's `fetched_at` in IST.
   Change since the previous rate uses the same purity as the price shown.
3. After a successful load, disable the device network (or use Chrome
   DevTools' Offline setting), then tap **Refresh**. The cached prices and
   original check time should remain and the offline message should appear.
   To test a cold restart in Chrome, keep the dev server online, block just
   the project's Supabase URL in DevTools, and reload at the same port.
4. Clear the site's storage with Supabase still blocked and reload. Home
   should show that there are no saved prices, then offer Retry. It should
   never show sample prices. Restore network access and retry.

Home labels data stale 24 hours after the backend's last check, including
on weekends. A manual refresh reads the cache view in Supabase. It does
not call metals.dev or trigger ingestion.
