# Schedule price ingestion

IBJA's [polling methodology](https://www.ibjarates.com/pdf/spot-polling-mechanism/spot-polling-mechanism.pdf)
places the end of polling around noon and 5 pm IST. Its
[publication terms](https://www.ibjarates.com/) exclude weekends and central
government holidays. The jobs allow about 15 minutes after polling and run
Monday through Friday. They still check on weekday holidays unless paused.

| Slot | IST | UTC | Default cron |
|---|---|---|---|
| AM publication | 12:15 pm | 06:45 | `45 6 * * 1-5` |
| PM publication | 5:15 pm | 11:45 | `45 11 * * 1-5` |

## Apply to hosted Supabase

Run from the linked repository root with Supabase CLI v3:

```powershell
supabase db push --remote --dry-run
supabase db push --remote
supabase functions deploy sync-metal-prices --use-api
```

The dry run should list `20261227000100_price_schedule.sql`. The migration
creates the guard and dispatch functions without enabling cron jobs.

In your project's Vault Dashboard, create a secret named
`price_ingest_token`. Paste the existing `PRICE_INGEST_TOKEN` value from
`.env.ingestion` directly into the Vault value field. Keep the matching
`PRICE_INGEST_TOKEN` in Edge Function secrets for verification. The recurring
job sends a signed request and never puts the reusable token in job SQL or
the HTTP request queue.

The Free plan allows 100 requests per month and resets on the 1st. This guard
uses UTC calendar months and counts both scheduled and manual Edge Function
attempts before the provider request, including failures. Enter this month's
already-used provider requests from before the guard (including the Step 4
smoke test and direct provider calls). Update this external usage count if
another consumer shares the API key. Use 0 only if there were no prior or
external calls. The weekday schedule uses at most 46 attempts in a month.
[Metals.dev pricing](https://metals.dev/pricing)

Run the following in the Supabase SQL Editor, replacing the project ref and
the `0` with the actual count of requests not already tracked by this guard:

```sql
insert into private.price_sync_external_usage (month_utc, requests)
values (date_trunc('month', now() at time zone 'UTC')::date, 0)
on conflict (month_utc) do update set requests = excluded.requests;

select private.configure_price_sync('https://YOUR_PROJECT_REF.supabase.co');
```

To change times, call the same function with two UTC cron strings after the
project URL. It updates the two named jobs in place. To pause either job,
use the active toggle in Supabase Cron. When upgrading the provider plan,
set `monthly_limit` in `private.price_sync_settings` to the new budget.
Metals.dev says IBJA access becomes paid-only on 1 January 2027. Once that
applies, Free checks cannot publish a complete batch. Pause the jobs or
switch to Copper before continuing IBJA ingestion.
[Metals.dev entitlement notice](https://metals.dev/symbols)

## Verify a scheduled run

```sql
select j.jobname, j.schedule, j.active, r.start_time, r.status
from cron.job j
left join cron.job_run_details r using (jobid)
where j.jobname in ('price-sync-ibja-am', 'price-sync-ibja-pm')
order by r.start_time desc nulls last
limit 10;

select d.slot, d.queued_at, d.request_id, r.status_code, r.content, r.timed_out
from private.price_sync_dispatches d
left join net._http_response r on r.id = d.request_id
order by d.queued_at desc
limit 10;
```

Cron success means the request was queued. HTTP 200 with `status: ok` and
`metals: 3` confirms the write. HTTP 429 with `monthly_quota_reached`
means the guard stopped the request before the provider call. Check shortly
after a run because pg_net responses expire, by default after six hours.
[Supabase pg_net](https://supabase.com/docs/guides/database/extensions/pg_net)

To smoke-test the same Vault dispatch path immediately, run
`select private.dispatch_price_sync('test');` in SQL Editor, then look up
its request ID in the response query above. An accepted test consumes one
provider request.
