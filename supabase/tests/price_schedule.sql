-- Run on an isolated database with the scheduling migration applied.
begin;
truncate private.price_sync_attempts, private.price_sync_external_usage;
update private.price_sync_settings set monthly_limit = 3 where singleton;
insert into private.price_sync_external_usage values (
  date_trunc('month', now() at time zone 'UTC')::date, 1
);
insert into private.price_sync_attempts values (
  gen_random_uuid(),
  (date_trunc('month', now() at time zone 'UTC') - interval '1 second') at time zone 'UTC'
);

do $$
declare
  attempt uuid := gen_random_uuid();
  client_role text;
begin
  set local role service_role;
  if public.reserve_price_sync_attempt(attempt) <> 'reserved'
      or public.reserve_price_sync_attempt(attempt) <> 'duplicate'
      or public.reserve_price_sync_attempt(gen_random_uuid()) <> 'reserved'
      or public.reserve_price_sync_attempt(gen_random_uuid()) <> 'quota_reached' then
    raise exception 'Monthly quota, prior usage, or nonce replay test failed';
  end if;
  reset role;

  foreach client_role in array array['anon', 'authenticated'] loop
    execute format('set local role %I', client_role);
    begin
      perform public.reserve_price_sync_attempt(gen_random_uuid());
      raise exception '% could reserve provider quota', client_role;
    exception when insufficient_privilege then null;
    end;
    begin
      perform private.dispatch_price_sync('test');
      raise exception '% could dispatch ingestion', client_role;
    exception when insufficient_privilege then null;
    end;
    reset role;
  end loop;
end;
$$;

rollback;
