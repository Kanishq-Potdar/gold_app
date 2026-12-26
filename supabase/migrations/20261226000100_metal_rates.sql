begin;

create table public.metal_price_history (
  metal text not null,
  source text not null,
  observed_at timestamptz not null,
  source_updated_at timestamptz,
  fetched_at timestamptz not null,
  batch_id uuid not null,
  price_inr_per_gram numeric not null
    check (price_inr_per_gram > 0 and price_inr_per_gram < 'Infinity'::numeric),
  fineness smallint check (fineness between 1 and 1000),
  primary key (metal, observed_at),
  check (
    (metal in ('gold', 'silver') and source = 'ibja' and fineness is not null)
    or (metal = 'platinum' and source = 'spot')
  ),
  check (isfinite(observed_at) and isfinite(fetched_at)),
  check (source_updated_at is null or isfinite(source_updated_at))
);

-- Store pointers to the two most recent observations for each metal.
create table public.metal_price_heads (
  metal text primary key,
  observed_at timestamptz not null,
  previous_observed_at timestamptz,
  foreign key (metal, observed_at)
    references public.metal_price_history (metal, observed_at),
  foreign key (metal, previous_observed_at)
    references public.metal_price_history (metal, observed_at),
  check (previous_observed_at < observed_at)
);

create view public.metal_prices_latest with (security_invoker = true) as
select current_rate.*,
       previous_rate.observed_at as previous_observed_at,
       previous_rate.price_inr_per_gram as previous_price_inr_per_gram,
       previous_rate.fineness as previous_fineness
from public.metal_price_heads as head
join public.metal_price_history as current_rate using (metal, observed_at)
left join public.metal_price_history as previous_rate
  on previous_rate.metal = head.metal
  and previous_rate.observed_at = head.previous_observed_at;

alter table public.metal_price_history enable row level security;
alter table public.metal_price_heads enable row level security;

create policy "Read published price history" on public.metal_price_history
  for select to anon, authenticated using (true);
create policy "Read published price heads" on public.metal_price_heads
  for select to anon, authenticated using (true);

revoke all on public.metal_price_history, public.metal_price_heads,
  public.metal_prices_latest from public, anon, authenticated, service_role;
grant select on public.metal_price_history, public.metal_price_heads,
  public.metal_prices_latest to anon, authenticated, service_role;
grant insert on public.metal_price_history to service_role;
grant insert, update on public.metal_price_heads to service_role;

-- Call once per successful provider batch. A missing metal or conflicting
-- replay raises an error and rolls back the invocation.
create function public.write_metal_price_batch(
  p_observed_at timestamptz,
  p_fetched_at timestamptz,
  p_rates jsonb
) returns void
language plpgsql
security invoker
set search_path = ''
as $$
declare
  quote record;
  batch_id uuid := gen_random_uuid();
begin
  if p_observed_at is null or p_fetched_at is null
     or jsonb_typeof(p_rates) is distinct from 'array' then
    raise exception 'Expected timestamps and a rates array' using errcode = '22023';
  end if;
  if jsonb_array_length(p_rates) <> 3 or (
    select count(distinct rate->>'metal') from jsonb_array_elements(p_rates) as rate
  ) <> 3 then
    raise exception 'Expected one rate for each of gold, silver and platinum'
      using errcode = '22023';
  end if;

  perform pg_advisory_xact_lock(1374062696, 1);
  for quote in
    select * from jsonb_to_recordset(p_rates) as rate(
      metal text, source text, price_inr_per_gram numeric, fineness smallint,
      source_updated_at timestamptz
    ) order by case rate.metal when 'gold' then 1 when 'silver' then 2 else 3 end
  loop
    insert into public.metal_price_history (
      metal, source, observed_at, source_updated_at, fetched_at, batch_id,
      price_inr_per_gram, fineness
    ) values (
      quote.metal, quote.source, p_observed_at, quote.source_updated_at,
      p_fetched_at, batch_id, quote.price_inr_per_gram, quote.fineness
    ) on conflict (metal, observed_at) do nothing;

    if not found and not exists (
      select 1 from public.metal_price_history as existing
      where existing.metal = quote.metal and existing.observed_at = p_observed_at
        and existing.source = quote.source
        and existing.price_inr_per_gram = quote.price_inr_per_gram
        and existing.fineness is not distinct from quote.fineness
        and existing.source_updated_at is not distinct from quote.source_updated_at
    ) then
      raise exception 'Conflicting observation for %', quote.metal using errcode = '23505';
    end if;

    insert into public.metal_price_heads (metal, observed_at, previous_observed_at)
    select quote.metal, max(recent.observed_at), min(recent.observed_at)
      filter (where recent.position = 2)
    from (
      select history.observed_at, row_number() over (order by history.observed_at desc) as position
      from public.metal_price_history as history
      where history.metal = quote.metal
      order by history.observed_at desc limit 2
    ) as recent
    on conflict (metal) do update set
      observed_at = excluded.observed_at,
      previous_observed_at = excluded.previous_observed_at;
  end loop;
end;
$$;

revoke all on function public.write_metal_price_batch(timestamptz, timestamptz, jsonb)
  from public, anon, authenticated, service_role;
grant execute on function public.write_metal_price_batch(timestamptz, timestamptz, jsonb)
  to service_role;

commit;
