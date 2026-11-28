-- LYNNAYA OUDOM PMS: CLOUD RESERVATION DATABASE
-- Run once in Supabase Dashboard > SQL Editor BEFORE deploying the v42 PWA.
-- The app uses its existing browser publishable key, so these policies allow anon
-- access. This is suitable only for a trusted/private staff deployment. For
-- production, enable Supabase Auth and replace anon policies with authenticated
-- staff policies before exposing the project publicly.

create table if not exists public.pms_reservation_store (
  property_id text primary key,
  room_bookings jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  updated_by text
);

alter table public.pms_reservation_store enable row level security;

-- Ensure the browser client has SQL privileges; RLS policies still control rows.
grant select, insert, update on table public.pms_reservation_store to anon, authenticated;

-- Include complete old/new row data in Realtime UPDATE events.
alter table public.pms_reservation_store replica identity full;

drop policy if exists "pms reservation anon read" on public.pms_reservation_store;
create policy "pms reservation anon read"
on public.pms_reservation_store for select to anon using (true);

drop policy if exists "pms reservation anon insert" on public.pms_reservation_store;
create policy "pms reservation anon insert"
on public.pms_reservation_store for insert to anon with check (true);

drop policy if exists "pms reservation anon update" on public.pms_reservation_store;
create policy "pms reservation anon update"
on public.pms_reservation_store for update to anon using (true) with check (true);

-- Enable live updates so reservation changes appear on other open devices.
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'pms_reservation_store'
  ) then
    alter publication supabase_realtime add table public.pms_reservation_store;
  end if;
end $$;

create index if not exists pms_reservation_store_updated_at_idx
  on public.pms_reservation_store (updated_at desc);
