-- LYNNAYA OUDOM PMS V80 — Supabase-backed User Administration
-- Run this in the SAME dedicated V80 STAGING Supabase project.
-- This migration does not create, reset, or delete any existing Auth users.
-- Passwords are held only by Supabase Auth; never store them in app state.

begin;

create table if not exists public.pms_staff_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null unique,
  display_name text not null default '',
  role text not null default 'staff',
  active boolean not null default true,
  property_id text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.pms_staff_profiles add column if not exists display_name text not null default '';
alter table public.pms_staff_profiles add column if not exists active boolean not null default true;
alter table public.pms_staff_profiles add column if not exists property_id text;
alter table public.pms_staff_profiles add column if not exists created_at timestamptz not null default now();
alter table public.pms_staff_profiles add column if not exists updated_at timestamptz not null default now();

alter table public.pms_staff_profiles drop constraint if exists pms_staff_profiles_role_check;
alter table public.pms_staff_profiles add constraint pms_staff_profiles_role_check
  check (role in ('main_admin','admin','manager','reception','housekeeping','cashier','staff'));

create index if not exists pms_staff_profiles_property_idx on public.pms_staff_profiles(property_id);
create index if not exists pms_staff_profiles_role_active_idx on public.pms_staff_profiles(role, active);

alter table public.pms_staff_profiles enable row level security;
revoke all on public.pms_staff_profiles from anon;
grant select on public.pms_staff_profiles to authenticated;

-- SECURITY DEFINER read helper prevents recursive RLS evaluation.
create or replace function public.pms_v80_can_read_staff_profile(p_target_property text)
returns boolean
language sql stable security definer
set search_path = public, auth
as $$
  select exists (
    select 1 from public.pms_staff_profiles actor
    where actor.id = auth.uid()
      and actor.active = true
      and (
        actor.role = 'main_admin'
        or (actor.role = 'admin' and actor.property_id = p_target_property)
      )
  );
$$;
revoke all on function public.pms_v80_can_read_staff_profile(text) from public;
grant execute on function public.pms_v80_can_read_staff_profile(text) to authenticated;

-- Remove older broad staff-management policies: writes are now performed only
-- by the authenticated swift-service Edge Function using the server-side key.
drop policy if exists pms_staff_admin_manage on public.pms_staff_profiles;
drop policy if exists v79_staging_staff_admin_manage on public.pms_staff_profiles;
drop policy if exists v80_staff_profile_client_write on public.pms_staff_profiles;
drop policy if exists pms_staff_read_self_or_admin on public.pms_staff_profiles;
drop policy if exists v79_staging_staff_read_self_or_admin on public.pms_staff_profiles;
drop policy if exists v80_staff_profile_read on public.pms_staff_profiles;
create policy v80_staff_profile_read on public.pms_staff_profiles
for select to authenticated
using (
  id = auth.uid()
  or public.pms_v80_can_read_staff_profile(property_id)
);

commit;

-- Verify existing profiles remain intact:
-- select id,email,display_name,role,active,property_id,created_at
-- from public.pms_staff_profiles order by created_at;
