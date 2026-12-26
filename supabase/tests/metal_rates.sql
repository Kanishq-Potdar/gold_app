-- Run with psql -v ON_ERROR_STOP=1 -f supabase/tests/metal_rates.sql
-- against a local Supabase database with the migration applied.
begin;

do $$
declare
  rates constant jsonb := '[
    {"metal":"gold","source":"ibja","price_inr_per_gram":12000,"fineness":995},
    {"metal":"silver","source":"ibja","price_inr_per_gram":150,"fineness":999},
    {"metal":"platinum","source":"spot","price_inr_per_gram":4000}
  ]';
  stamp constant timestamptz := '2030-01-01 00:00:00+00';
  client_role text;
  relation text;
  attempted_write text;
begin
  set local role service_role;
  perform public.write_metal_price_batch(stamp, stamp, rates);
  perform public.write_metal_price_batch(stamp, stamp, rates);
  if (select count(*) from public.metal_price_history where observed_at = stamp) <> 3
     or (select count(distinct batch_id) from public.metal_price_history where observed_at = stamp) <> 1
     or (select count(*) from public.metal_prices_latest
         where observed_at = stamp and previous_observed_at is null) <> 3 then
    raise exception 'Initial batch, shared batch ID or idempotency failed';
  end if;

  begin
    perform public.write_metal_price_batch(
      stamp + interval '1 hour', stamp, jsonb_set(rates, '{1,source}', '"spot"')
    );
    raise exception 'Wrong source accepted';
  exception when check_violation then
    null;
  end;
  if exists (select 1 from public.metal_price_history where observed_at > stamp)
     or (select count(*) from public.metal_prices_latest where observed_at = stamp) <> 3 then
    raise exception 'A failed batch left partial writes';
  end if;

  begin
    perform public.write_metal_price_batch(
      stamp, stamp, jsonb_set(rates, '{2,price_inr_per_gram}', '4001')
    );
    raise exception 'Conflicting replay accepted';
  exception when unique_violation then
    null;
  end;

  begin
    perform public.write_metal_price_batch(
      stamp + interval '1 hour', stamp, jsonb_set(rates, '{0,fineness}', 'null')
    );
    raise exception 'Unknown IBJA fineness accepted';
  exception when check_violation then
    null;
  end;

  begin
    perform public.write_metal_price_batch(stamp + interval '1 hour', stamp, rates - 0);
    raise exception 'Incomplete batch accepted';
  exception when invalid_parameter_value then
    null;
  end;

  perform public.write_metal_price_batch(
    stamp + interval '2 hours', stamp + interval '2 hours',
    jsonb_set(rates, '{0,price_inr_per_gram}', '12020')
  );
  perform public.write_metal_price_batch(
    stamp + interval '1 hour', stamp + interval '2 hours',
    jsonb_set(rates, '{0,price_inr_per_gram}', '12010')
  );
  if not exists (
    select 1 from public.metal_prices_latest
    where metal = 'gold' and observed_at = stamp + interval '2 hours'
      and price_inr_per_gram = 12020 and previous_price_inr_per_gram = 12010
      and previous_observed_at = stamp + interval '1 hour'
      and previous_fineness = 995
  ) then
    raise exception 'Latest or previous rate regressed after out-of-order insert';
  end if;
  reset role;

  foreach client_role in array array['anon', 'authenticated'] loop
    execute format('set local role %I', client_role);
    if (select count(*) from public.metal_prices_latest
        where observed_at = stamp + interval '2 hours') <> 3
       or (select count(*) from public.metal_price_history
           where observed_at between stamp and stamp + interval '2 hours') <> 9 then
      raise exception '% could not read price data', client_role;
    end if;

    foreach relation in array array['metal_price_history', 'metal_price_heads'] loop
      foreach attempted_write in array array[
        format('insert into public.%I default values', relation),
        format('update public.%I set metal = ''gold''', relation),
        format('delete from public.%I', relation)
      ] loop
        begin
          execute attempted_write;
          raise exception '% could write to %', client_role, relation;
        exception when insufficient_privilege then
          null;
        end;
      end loop;
    end loop;

    begin
      perform public.write_metal_price_batch(stamp, stamp, rates);
      raise exception '% could execute the backend writer', client_role;
    exception when insufficient_privilege then
      null;
    end;
    reset role;
  end loop;
  raise notice 'PASS: public reads, denied writes and RPC, source/fineness rules, atomic rollback, replay and previous rate';
end;
$$;

rollback;
