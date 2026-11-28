-- LYNNAYA OUDOM PMS/POS V73 — OPERATIONAL APP STATE CLOUD STORAGE
-- Run once in Supabase Dashboard > SQL Editor before deploying V73.
-- This is an additive migration: it does not alter or delete pms_reservation_store.
-- Data is separated by property_id and storage_key. The browser app writes only
-- an explicit allowlist of operational keys; staff credentials and API keys are excluded.

create table if not exists public.pms_app_state_store (
  property_id text not null,
  storage_key text not null,
  state_value jsonb not null,
  updated_at timestamptz not null default now(),
  updated_by text,
  primary key (property_id, storage_key)
);

alter table public.pms_app_state_store enable row level security;
grant select, insert, update on table public.pms_app_state_store to authenticated;

drop policy if exists "pms app state authenticated read" on public.pms_app_state_store;
create policy "pms app state authenticated read"
on public.pms_app_state_store for select to authenticated
using (auth.uid() is not null);

drop policy if exists "pms app state authenticated insert" on public.pms_app_state_store;
create policy "pms app state authenticated insert"
on public.pms_app_state_store for insert to authenticated
with check (auth.uid() is not null);

drop policy if exists "pms app state authenticated update" on public.pms_app_state_store;
create policy "pms app state authenticated update"
on public.pms_app_state_store for update to authenticated
using (auth.uid() is not null) with check (auth.uid() is not null);

create index if not exists pms_app_state_store_updated_at_idx
on public.pms_app_state_store (property_id, updated_at desc);
