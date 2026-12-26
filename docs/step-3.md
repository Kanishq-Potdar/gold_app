# Price sources and database

Gold and silver use IBJA. Platinum uses spot. A missing IBJA quote never becomes
a spot quote. Ingestion supplies the confirmed fineness of 999 parts per
thousand for both IBJA quotes.

Gold conversion multiplies the INR/g quote by the display fineness divided
by the quoted fineness. The 24K, 22K, 18K and 14K targets are 999, 916, 750
and 585, respectively. Silver and platinum retain the value at their quoted basis.
An unknown platinum fineness stays unspecified.

## Read and write

Read `metal_prices_latest` for the current and previous observations or
`metal_price_history` for time series. The app has read-only access under
both `anon` and `authenticated`. The backend calls
`write_metal_price_batch(p_observed_at, p_fetched_at, p_rates)` with one
normalized INR/g quote for each metal. Each quote needs `metal`, `source`,
`price_inr_per_gram` and `fineness`. Supply `source_updated_at` only when
the provider supplies a timestamp for that quote.

`observed_at` identifies the observation batch. Use the provider's feed
timestamp when available. `fetched_at` records when the backend checked the
feed. A feed or fetch timestamp does not establish an IBJA fixing time. A
missing or invalid quote aborts the batch, leaving the prior published prices
in place. Identical replays do not create duplicate observations.

Show the source, the “Last checked” time from `fetched_at`, and “excl. GST and making
charges”. For the Home change, compare against the previous observation at
the same display purity before applying markup. The History screen will
offer 1 week and 1 month.

## Verify locally

Apply the migration to an empty local Supabase database. With
`LOCAL_DATABASE_URL` pointing to that database, run:

```powershell
psql "$env:LOCAL_DATABASE_URL" -v ON_ERROR_STOP=1 -f supabase/tests/metal_rates.sql
cd app
flutter test --reporter expanded
```

The SQL test checks both client roles, backend-only writes, rollback of
invalid batches, replay behavior, and previous observations. Its test data
is rolled back.
