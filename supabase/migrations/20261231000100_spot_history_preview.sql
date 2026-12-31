begin;

-- Temporary daily spot observations for tester builds. This table never
-- feeds the live quote view or the previous-rate calculation.
create table public.spot_history_preview (
  metal text not null check (metal in ('gold', 'silver', 'platinum')),
  observed_on date not null check (isfinite(observed_on)),
  price_inr_per_gram numeric not null
    check (price_inr_per_gram > 0 and price_inr_per_gram < 'Infinity'::numeric),
  primary key (metal, observed_on)
);

alter table public.spot_history_preview enable row level security;
revoke all on public.spot_history_preview
  from public, anon, authenticated, service_role;
grant select on public.spot_history_preview to anon, authenticated;
create policy "Read test spot history" on public.spot_history_preview
  for select to anon, authenticated using (true);

commit;
