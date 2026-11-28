-- LYNNAYA OUDOM PMS/POS V79 STAGING — SECURE CLOUD STORAGE REPAIR
-- Run ONLY in Roommaster-iq staging project: xrwilufgneaoitwratgt
-- Additive and non-destructive. Does not delete or rewrite existing hotel,
-- staff, membership, reservation, folio, POS, or local browser data.
-- The application patch uses the authenticated staff profile's property_id
-- (the Lynnaya hotel UUID) instead of the browser-local label 'property-1'.

begin;

-- Fail safely if this is not the expected staging hotel/account configuration.
do $$
begin
  if not exists (
    select 1 from public.pms_hotels
    where id = 'ef13bf43-04e8-4aef-8936-16b86759dc8d'::uuid
      and hotel_name = 'Lynnaya Oudom Resort'
      and status = 'active'
  ) then
    raise exception 'Expected active Lynnaya Oudom Resort staging hotel was not found. No cloud tables were changed.';
  end if;

  if not exists (
    select 1
    from public.pms_staff_profiles p
    join public.pms_hotel_memberships m
      on m.user_id = p.id
     and m.hotel_id = 'ef13bf43-04e8-4aef-8936-16b86759dc8d'::uuid
    where p.id = '8fab8b3a-43e7-41b4-8f03-f0655494bf23'::uuid
      and lower(p.email) = 'meunoudom9@gmail.com'
      and p.role = 'main_admin'
      and p.active = true
      and p.property_id = 'ef13bf43-04e8-4aef-8936-16b86759dc8d'
      and m.role = 'main_admin'
      and m.active = true
  ) then
    raise exception 'Expected active Main Admin profile and hotel membership were not found. No cloud tables were changed.';
  end if;
end $$;

-- Reservation snapshot store (one JSONB snapshot per hotel).
create table if not exists public.pms_reservation_store (
  property_id text primary key,
  room_bookings jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  updated_by text
);

-- Operational PMS/POS state store (one JSONB value per hotel/storage key).
create table if not exists public.pms_app_state_store (
  property_id text not null,
  storage_key text not null,
  state_value jsonb not null,
  updated_at timestamptz not null default now(),
  updated_by text,
  primary key (property_id, storage_key)
);

alter table public.pms_reservation_store enable row level security;
alter table public.pms_app_state_store enable row level security;

-- No anonymous access. Browser clients must have a valid Supabase Auth session.
revoke all on public.pms_reservation_store from anon, public;
revoke all on public.pms_app_state_store from anon, public;
grant select, insert, update on public.pms_reservation_store to authenticated;
grant select, insert, update on public.pms_app_state_store to authenticated;

-- Reservation data is available only to active hotel members with a role that
-- handles reservations. The hotel_id UUID must match the property's text ID.
drop policy if exists pms_reservation_member_read on public.pms_reservation_store;
create policy pms_reservation_member_read
on public.pms_reservation_store for select to authenticated
using (
  exists (
    select 1
    from public.pms_staff_profiles p
    join public.pms_hotel_memberships m on m.user_id = p.id
    where p.id = auth.uid()
      and p.active = true
      and m.active = true
      and m.hotel_id::text = pms_reservation_store.property_id
      and m.role in ('main_admin','admin','manager','reception')
  )
);

drop policy if exists pms_reservation_member_insert on public.pms_reservation_store;
create policy pms_reservation_member_insert
on public.pms_reservation_store for insert to authenticated
with check (
  exists (
    select 1
    from public.pms_staff_profiles p
    join public.pms_hotel_memberships m on m.user_id = p.id
    where p.id = auth.uid()
      and p.active = true
      and m.active = true
      and m.hotel_id::text = pms_reservation_store.property_id
      and m.role in ('main_admin','admin','manager','reception')
  )
);

drop policy if exists pms_reservation_member_update on public.pms_reservation_store;
create policy pms_reservation_member_update
on public.pms_reservation_store for update to authenticated
using (
  exists (
    select 1
    from public.pms_staff_profiles p
    join public.pms_hotel_memberships m on m.user_id = p.id
    where p.id = auth.uid()
      and p.active = true
      and m.active = true
      and m.hotel_id::text = pms_reservation_store.property_id
      and m.role in ('main_admin','admin','manager','reception')
  )
)
with check (
  exists (
    select 1
    from public.pms_staff_profiles p
    join public.pms_hotel_memberships m on m.user_id = p.id
    where p.id = auth.uid()
      and p.active = true
      and m.active = true
      and m.hotel_id::text = pms_reservation_store.property_id
      and m.role in ('main_admin','admin','manager','reception')
  )
);

-- The current V73 client syncs a combined operational-state allowlist that
-- includes folios, receivables/payables, POS sales and audit data. Until the
-- client is split into per-role/per-key stores, limit this combined store to
-- management roles rather than exposing financial records to all staff.
drop policy if exists pms_app_state_management_read on public.pms_app_state_store;
create policy pms_app_state_management_read
on public.pms_app_state_store for select to authenticated
using (
  exists (
    select 1
    from public.pms_staff_profiles p
    join public.pms_hotel_memberships m on m.user_id = p.id
    where p.id = auth.uid()
      and p.active = true
      and m.active = true
      and m.hotel_id::text = pms_app_state_store.property_id
      and m.role in ('main_admin','admin','manager')
  )
);

drop policy if exists pms_app_state_management_insert on public.pms_app_state_store;
create policy pms_app_state_management_insert
on public.pms_app_state_store for insert to authenticated
with check (
  exists (
    select 1
    from public.pms_staff_profiles p
    join public.pms_hotel_memberships m on m.user_id = p.id
    where p.id = auth.uid()
      and p.active = true
      and m.active = true
      and m.hotel_id::text = pms_app_state_store.property_id
      and m.role in ('main_admin','admin','manager')
  )
);

drop policy if exists pms_app_state_management_update on public.pms_app_state_store;
create policy pms_app_state_management_update
on public.pms_app_state_store for update to authenticated
using (
  exists (
    select 1
    from public.pms_staff_profiles p
    join public.pms_hotel_memberships m on m.user_id = p.id
    where p.id = auth.uid()
      and p.active = true
      and m.active = true
      and m.hotel_id::text = pms_app_state_store.property_id
      and m.role in ('main_admin','admin','manager')
  )
)
with check (
  exists (
    select 1
    from public.pms_staff_profiles p
    join public.pms_hotel_memberships m on m.user_id = p.id
    where p.id = auth.uid()
      and p.active = true
      and m.active = true
      and m.hotel_id::text = pms_app_state_store.property_id
      and m.role in ('main_admin','admin','manager')
  )
);

create index if not exists pms_reservation_store_updated_at_idx
  on public.pms_reservation_store (updated_at desc);
create index if not exists pms_app_state_store_updated_at_idx
  on public.pms_app_state_store (property_id, updated_at desc);

-- Realtime is used by the reservation sync path. Keep publication setup safe
-- if this table is already registered.
alter table public.pms_reservation_store replica identity full;
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (
       select 1 from pg_publication_tables
       where pubname = 'supabase_realtime'
         and schemaname = 'public'
         and tablename = 'pms_reservation_store'
     ) then
    alter publication supabase_realtime add table public.pms_reservation_store;
  end if;
end $$;

notify pgrst, 'reload schema';
commit;

-- Verification after commit:
-- select table_name from information_schema.tables
-- where table_schema='public' and table_name in ('pms_reservation_store','pms_app_state_store')
-- order by table_name;
-- select policyname, tablename, roles, cmd from pg_policies
-- where schemaname='public' and tablename in ('pms_reservation_store','pms_app_state_store')
-- order by tablename, policyname;
