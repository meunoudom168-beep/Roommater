-- LYNNAYA OUDOM PMS v65: promote the intended Main Admin and separate that role.
-- Run in the EXISTING Lynnaya Supabase project only after confirming that
-- oud... is the correct Main Admin Auth account. This script does not delete data.
-- Never put a service_role key in the website.
begin;

do $$
begin
  if not exists (select 1 from auth.users where lower(email)=lower('oudommeun9@gmail.com')) then
    raise exception 'Main Admin Auth account oud... was not found. Create/verify the correct Auth user before running this migration.';
  end if;
  if to_regclass('public.pms_staff_profiles') is null then
    raise exception 'pms_staff_profiles table is missing. Complete the v64 secure-auth setup first.';
  end if;
end $$;

alter table public.pms_staff_profiles drop constraint if exists pms_staff_profiles_role_check;
alter table public.pms_staff_profiles
  add constraint pms_staff_profiles_role_check check (role in ('main_admin','admin','staff'));

insert into public.pms_staff_profiles(id,email,display_name,role,active)
select id,email,coalesce(nullif(raw_user_meta_data->>'full_name',''),'Main Administrator'),'main_admin',true
from auth.users where lower(email)=lower('oudommeun9@gmail.com')
on conflict (id) do update set email=excluded.email, role='main_admin', active=true, updated_at=now();

create or replace function public.pms_is_admin()
returns boolean language sql stable security definer set search_path = public, auth
as $$ select exists (
  select 1 from public.pms_staff_profiles p
  where p.id=auth.uid() and p.active=true and p.role in ('main_admin','admin')
); $$;

create or replace function public.pms_is_main_admin()
returns boolean language sql stable security definer set search_path = public, auth
as $$ select exists (
  select 1 from public.pms_staff_profiles p
  where p.id=auth.uid() and p.active=true and p.role='main_admin'
); $$;

revoke all on function public.pms_is_admin() from public;
revoke all on function public.pms_is_main_admin() from public;
grant execute on function public.pms_is_admin() to authenticated;
grant execute on function public.pms_is_main_admin() to authenticated;
commit;

-- Expected roles after migration:
-- oudommeun9@gmail.com      -> main_admin
-- meunoudom168@gmail.com    -> admin (unchanged)
