-- LYNNAYA PMS/POS V79 STAGING ONLY — STAFF AUTH FOUNDATION
-- Run ONLY in the dedicated V79 STAGING Supabase project.
-- This script does not create Auth users, passwords, or production records.
-- Create the staging Auth user in Supabase Dashboard first, then run the
-- separate V79-STAGING-MAIN-ADMIN-BOOTSTRAP.sql after editing its email.

begin;

create table if not exists public.pms_staff_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null unique,
  display_name text not null default '',
  role text not null default 'staff',
  active boolean not null default true,
  property_id text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint pms_staff_profiles_role_check
    check (role in ('main_admin','admin','manager','reception','housekeeping','cashier','staff'))
);

alter table public.pms_staff_profiles
  add column if not exists property_id text;

alter table public.pms_staff_profiles
  drop constraint if exists pms_staff_profiles_role_check;
alter table public.pms_staff_profiles
  add constraint pms_staff_profiles_role_check
  check (role in ('main_admin','admin','manager','reception','housekeeping','cashier','staff'));

alter table public.pms_staff_profiles enable row level security;
revoke all on public.pms_staff_profiles from anon;
grant select, insert, update, delete on public.pms_staff_profiles to authenticated;

-- SECURITY DEFINER helpers avoid recursive profile-table RLS evaluation.
create or replace function public.pms_is_active_staff()
returns boolean
language sql stable security definer
set search_path = public, auth
as $$
  select exists (
    select 1 from public.pms_staff_profiles p
    where p.id = auth.uid() and p.active = true
  );
$$;

create or replace function public.pms_is_admin()
returns boolean
language sql stable security definer
set search_path = public, auth
as $$
  select exists (
    select 1 from public.pms_staff_profiles p
    where p.id = auth.uid() and p.active = true
      and p.role in ('main_admin','admin')
  );
$$;

create or replace function public.pms_is_main_admin()
returns boolean
language sql stable security definer
set search_path = public, auth
as $$
  select exists (
    select 1 from public.pms_staff_profiles p
    where p.id = auth.uid() and p.active = true
      and p.role = 'main_admin'
  );
$$;

revoke all on function public.pms_is_active_staff() from public;
revoke all on function public.pms_is_admin() from public;
revoke all on function public.pms_is_main_admin() from public;
grant execute on function public.pms_is_active_staff() to authenticated;
grant execute on function public.pms_is_admin() to authenticated;
grant execute on function public.pms_is_main_admin() to authenticated;

drop policy if exists pms_staff_read_self_or_admin on public.pms_staff_profiles;
drop policy if exists pms_staff_admin_manage on public.pms_staff_profiles;
drop policy if exists v79_staging_staff_read_self_or_admin on public.pms_staff_profiles;
drop policy if exists v79_staging_staff_admin_manage on public.pms_staff_profiles;
create policy v79_staging_staff_read_self_or_admin
  on public.pms_staff_profiles for select to authenticated
  using (id = auth.uid() or public.pms_is_admin());
create policy v79_staging_staff_admin_manage
  on public.pms_staff_profiles for all to authenticated
  using (public.pms_is_admin()) with check (public.pms_is_admin());

commit;

-- Verification query (run after commit):
-- select to_regclass('public.pms_staff_profiles') as staff_profile_table;
-- select column_name, data_type from information_schema.columns
-- where table_schema='public' and table_name='pms_staff_profiles'
-- order by ordinal_position;
