-- LYNNAYA PMS/POS V79 STAGING — CREATE THE FIRST STAGING MAIN ADMIN PROFILE
-- 1) First create/invite this user in Supabase Dashboard > Authentication > Users.
-- 2) Replace the email below with the exact staging Auth user's email.
-- 3) Run this in the SAME dedicated V79 STAGING project, after the staff-auth
--    foundation script. Never use a production database for this step.

begin;
do $$
declare
  staging_admin_email text := lower(trim('REPLACE-WITH-STAGING-MAIN-ADMIN-EMAIL'));
  staging_admin_id uuid;
begin
  if staging_admin_email = 'replace-with-staging-main-admin-email'
     or position('@' in staging_admin_email) = 0 then
    raise exception 'Edit the staging Main Admin email placeholder before running this script.';
  end if;

  select id into staging_admin_id
  from auth.users
  where lower(email) = staging_admin_email
  limit 1;

  if staging_admin_id is null then
    raise exception 'No Supabase Auth user found for %. Create the staging Auth user first.', staging_admin_email;
  end if;

  insert into public.pms_staff_profiles
    (id, email, display_name, role, active, property_id)
  values
    (staging_admin_id, staging_admin_email, 'Staging Main Administrator', 'main_admin', true, 'LYNNAYA-STAGING')
  on conflict (id) do update
    set email = excluded.email,
        display_name = excluded.display_name,
        role = 'main_admin',
        active = true,
        property_id = 'LYNNAYA-STAGING',
        updated_at = now();
end $$;
commit;

-- Verify the staging Main Admin profile:
-- select id,email,role,active,property_id
-- from public.pms_staff_profiles
-- where lower(email)=lower('REPLACE-WITH-STAGING-MAIN-ADMIN-EMAIL');
