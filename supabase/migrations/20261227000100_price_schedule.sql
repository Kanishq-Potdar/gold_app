begin;

create extension if not exists pg_cron;
create extension if not exists pg_net with schema extensions;
create extension if not exists pgcrypto with schema extensions;

create schema if not exists private;

create table private.price_sync_settings (
  singleton boolean primary key default true check (singleton),
  monthly_limit integer not null default 100 check (monthly_limit between 1 and 500000),
  project_url text check (project_url ~ '^https://[a-z0-9]{20}\.supabase\.co$')
);
insert into private.price_sync_settings default values;

create table private.price_sync_external_usage (
  month_utc date primary key check (extract(day from month_utc) = 1),
  requests integer not null check (requests >= 0)
);

create table private.price_sync_attempts (
  attempt_id uuid primary key,
  reserved_at timestamptz not null
);
create index price_sync_attempts_reserved_at_idx on private.price_sync_attempts (reserved_at);

create table private.price_sync_dispatches (
  request_id bigint primary key,
  slot text not null check (slot in ('am', 'pm', 'test')),
  queued_at timestamptz not null default clock_timestamp()
);

-- Reserve before contacting the provider. A failed or ambiguous HTTP call
-- still counts. Manual calls use this same reservation path.
create function public.reserve_price_sync_attempt(p_attempt_id uuid)
returns text
language plpgsql security definer set search_path = ''
as $$
declare
  booked_at timestamptz;
  v_month date;
  start_at timestamptz;
  end_at timestamptz;
  budget integer;
  used bigint;
begin
  if p_attempt_id is null then
    raise exception 'An attempt ID is required' using errcode = '22023';
  end if;
  select monthly_limit into strict budget from private.price_sync_settings
    where singleton for update;
  booked_at := clock_timestamp();
  v_month := date_trunc('month', booked_at at time zone 'UTC')::date;
  start_at := v_month::timestamp at time zone 'UTC';
  end_at := (v_month + interval '1 month') at time zone 'UTC';
  if exists (select 1 from private.price_sync_attempts where attempt_id = p_attempt_id) then
    return 'duplicate';
  end if;
  select count(*) + coalesce((
    select external.requests from private.price_sync_external_usage as external
    where external.month_utc = v_month
  ), 0) into used
  from private.price_sync_attempts where reserved_at >= start_at and reserved_at < end_at;
  if used >= budget then return 'quota_reached'; end if;
  insert into private.price_sync_attempts values (p_attempt_id, booked_at);
  return 'reserved';
end;
$$;

revoke all on function public.reserve_price_sync_attempt(uuid)
  from public, anon, authenticated, service_role;
grant execute on function public.reserve_price_sync_attempt(uuid) to service_role;

-- Keep the reusable Vault token out of pg_net's queued headers. Send a
-- short-lived signature for a single attempt instead.
create function private.dispatch_price_sync(p_slot text)
returns bigint
language plpgsql set search_path = ''
as $$
declare
  target_url text;
  token text;
  issued_at text := floor(extract(epoch from clock_timestamp()))::bigint::text;
  nonce text := gen_random_uuid()::text;
  signature text;
  queued_id bigint;
begin
  if p_slot is null or p_slot not in ('am', 'pm', 'test') then
    raise exception 'Invalid price sync slot';
  end if;
  select project_url into target_url from private.price_sync_settings where singleton;
  select decrypted_secret into token from vault.decrypted_secrets
    where name = 'price_ingest_token';
  if target_url is null or token is null or token !~ '^[a-f0-9]{64}$' then
    raise exception 'Price sync URL or Vault token is not configured';
  end if;
  signature := encode(extensions.hmac(
    convert_to('sync-metal-prices:' || issued_at || ':' || nonce, 'UTF8'),
    convert_to(token, 'UTF8'), 'sha256'
  ), 'hex');
  select net.http_post(
    url := target_url || '/functions/v1/sync-metal-prices',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'X-Price-Sync-Time', issued_at,
      'X-Price-Sync-Nonce', nonce,
      'X-Price-Sync-Signature', signature
    ),
    body := '{}'::jsonb,
    timeout_milliseconds := 45000
  ) into queued_id;
  insert into private.price_sync_dispatches (request_id, slot) values (queued_id, p_slot);
  return queued_id;
end;
$$;

create function private.configure_price_sync(
  p_project_url text,
  p_am_cron text default '45 6 * * 1-5',
  p_pm_cron text default '45 11 * * 1-5'
) returns void
language plpgsql set search_path = ''
as $$
begin
  if p_project_url is null then raise exception 'Project URL is required'; end if;
  if coalesce(current_setting('cron.timezone', true), 'GMT') not in ('UTC', 'GMT', 'Etc/UTC', 'Etc/GMT') then
    raise exception 'Expected a UTC cron scheduler';
  end if;
  if not exists (
    select 1 from vault.decrypted_secrets
    where name = 'price_ingest_token' and decrypted_secret ~ '^[a-f0-9]{64}$'
  ) then
    raise exception 'Configure price_ingest_token in Supabase Vault first';
  end if;
  update private.price_sync_settings set project_url = p_project_url where singleton;
  perform cron.schedule('price-sync-ibja-am', p_am_cron, 'select private.dispatch_price_sync(''am'');');
  perform cron.schedule('price-sync-ibja-pm', p_pm_cron, 'select private.dispatch_price_sync(''pm'');');
end;
$$;

revoke all on function private.dispatch_price_sync(text),
  private.configure_price_sync(text, text, text)
  from public, anon, authenticated, service_role;
revoke all on private.price_sync_settings, private.price_sync_external_usage,
  private.price_sync_attempts, private.price_sync_dispatches
  from public, anon, authenticated, service_role;

commit;
