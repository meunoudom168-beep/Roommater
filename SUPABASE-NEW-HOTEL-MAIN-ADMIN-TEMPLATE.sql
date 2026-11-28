-- LYNNAYA OUDOM PMS V66: MAIN ADMIN BOOTSTRAP FOR A NEW HOTEL PROJECT ONLY.
-- Before running, create the first hotel owner in Authentication > Users,
-- then replace YOUR_MAIN_ADMIN_EMAIL below with that exact email.
-- This is a role bootstrap helper, not the complete PMS schema installation.
-- Run SUPABASE-V64-SECURE-AUTH-RLS.sql first, then run this file.
-- The target hotel's Main Admin credentials are verified by the V66 app against
-- this project's own Supabase Auth and pms_staff_profiles records.
begin;

do $$
declare owner_id uuid;
        owner_email text := lower('YOUR_MAIN_ADMIN_EMAIL');
begin
  if owner_email='your_main_admin_email' or position('@' in owner_email)=0 then
    raise exception 'Replace YOUR_MAIN_ADMIN_EMAIL with the real Main Admin email for this hotel.';
  end if;
  select id into owner_id from auth.users where lower(email)=owner_email limit 1;
  if owner_id is null then
    raise exception 'Create this hotel Main Admin Auth user first, then run this template.';
  end if;
  if to_regclass('public.pms_staff_profiles') is null then
    raise exception 'Run the PMS secure-auth schema setup before this role bootstrap.';
  end if;
  alter table public.pms_staff_profiles drop constraint if exists pms_staff_profiles_role_check;
  alter table public.pms_staff_profiles add constraint pms_staff_profiles_role_check
    check (role in ('main_admin','admin','staff'));
  insert into public.pms_staff_profiles(id,email,display_name,role,active)
  values(owner_id,owner_email,'Main Administrator','main_admin',true)
  on conflict (id) do update set email=excluded.email,role='main_admin',active=true,updated_at=now();
end $$;

create or replace function public.pms_is_admin()
returns boolean language sql stable security definer set search_path = public, auth
as $$ select exists (select 1 from public.pms_staff_profiles p where p.id=auth.uid() and p.active=true and p.role in ('main_admin','admin')); $$;
create or replace function public.pms_is_main_admin()
returns boolean language sql stable security definer set search_path = public, auth
as $$ select exists (select 1 from public.pms_staff_profiles p where p.id=auth.uid() and p.active=true and p.role='main_admin'); $$;
revoke all on function public.pms_is_admin() from public;
revoke all on function public.pms_is_main_admin() from public;
grant execute on function public.pms_is_admin() to authenticated;
grant execute on function public.pms_is_main_admin() to authenticated;
commit;
