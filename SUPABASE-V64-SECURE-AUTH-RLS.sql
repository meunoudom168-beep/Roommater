-- LYNNAYA OUDOM PMS v64 — SECURE STAFF AUTHENTICATION + BASELINE RLS
-- IMPORTANT: Back up your Supabase project before running this script.
-- First create/invite the Administrator Auth user with this email in
-- Supabase Dashboard > Authentication > Users, then run this SQL.
-- Never put a service_role key in the website or send a password in chat.

begin;

create table if not exists public.pms_staff_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null unique,
  display_name text not null default '',
  role text not null default 'staff' check (role in ('admin','staff')),
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.pms_staff_profiles enable row level security;
revoke all on public.pms_staff_profiles from anon;
grant select, insert, update, delete on public.pms_staff_profiles to authenticated;

create or replace function public.pms_is_active_staff()
returns boolean language sql stable security definer set search_path = public, auth
as $$ select exists (select 1 from public.pms_staff_profiles p where p.id = auth.uid() and p.active = true); $$;
create or replace function public.pms_is_admin()
returns boolean language sql stable security definer set search_path = public, auth
as $$ select exists (select 1 from public.pms_staff_profiles p where p.id = auth.uid() and p.active = true and p.role = 'admin'); $$;
revoke all on function public.pms_is_active_staff() from public;
revoke all on function public.pms_is_admin() from public;
grant execute on function public.pms_is_active_staff() to authenticated;
grant execute on function public.pms_is_admin() to authenticated;

drop policy if exists pms_staff_read_self_or_admin on public.pms_staff_profiles;
drop policy if exists pms_staff_admin_manage on public.pms_staff_profiles;
create policy pms_staff_read_self_or_admin on public.pms_staff_profiles
for select to authenticated using (id = auth.uid() or public.pms_is_admin());
create policy pms_staff_admin_manage on public.pms_staff_profiles
for all to authenticated using (public.pms_is_admin()) with check (public.pms_is_admin());

-- Bootstrap only the named first Administrator. This will fail clearly if the
-- Auth user has not been created yet. Run this migration only after creating it.
do $$
declare admin_id uuid;
begin
  select id into admin_id from auth.users where lower(email) = lower('meunoudom9@gmail.com') limit 1;
  if admin_id is null then
    raise exception 'Create the Supabase Auth user meunoudom9@gmail.com first, then rerun this SQL.';
  end if;
  insert into public.pms_staff_profiles(id,email,display_name,role,active)
  values(admin_id,'meunoudom9@gmail.com','Main Administrator','admin',true)
  on conflict (id) do update set email=excluded.email, role='admin', active=true, updated_at=now();
end $$;

-- Replace all existing policies on the app's three shared tables so permissive
-- legacy anon policies cannot OR-bypass the new authenticated-only rules.
do $$
declare p record;
begin
  for p in select schemaname, tablename, policyname from pg_policies
    where schemaname='public' and tablename in ('pms_reservation_store','pms_news_posts','pdf_documents')
  loop execute format('drop policy %I on %I.%I',p.policyname,p.schemaname,p.tablename); end loop;
end $$;

alter table public.pms_reservation_store enable row level security;
alter table public.pms_news_posts enable row level security;
alter table public.pdf_documents enable row level security;
revoke all on public.pms_reservation_store, public.pms_news_posts, public.pdf_documents from anon;
grant select, insert, update on public.pms_reservation_store to authenticated;
grant select, insert, update, delete on public.pms_news_posts to authenticated;
grant select, insert, delete on public.pdf_documents to authenticated;

create policy pms_reservation_staff_select on public.pms_reservation_store for select to authenticated using (public.pms_is_active_staff());
create policy pms_reservation_staff_insert on public.pms_reservation_store for insert to authenticated with check (public.pms_is_active_staff());
create policy pms_reservation_staff_update on public.pms_reservation_store for update to authenticated using (public.pms_is_active_staff()) with check (public.pms_is_active_staff());
create policy pms_news_staff_select on public.pms_news_posts for select to authenticated using (public.pms_is_active_staff());
create policy pms_news_staff_insert on public.pms_news_posts for insert to authenticated with check (public.pms_is_active_staff());
create policy pms_news_staff_update on public.pms_news_posts for update to authenticated using (public.pms_is_active_staff()) with check (public.pms_is_active_staff());
create policy pms_news_admin_delete on public.pms_news_posts for delete to authenticated using (public.pms_is_admin());
create policy pms_pdf_staff_select on public.pdf_documents for select to authenticated using (public.pms_is_active_staff());
create policy pms_pdf_staff_insert on public.pdf_documents for insert to authenticated with check (public.pms_is_active_staff());
create policy pms_pdf_admin_delete on public.pdf_documents for delete to authenticated using (public.pms_is_admin());

-- Replace only PDF-bucket policies; leave unrelated Storage buckets untouched.
do $$
declare p record;
begin
  for p in select policyname from pg_policies where schemaname='storage' and tablename='objects'
    and (coalesce(qual,'') ilike '%pdf-files%' or coalesce(with_check,'') ilike '%pdf-files%' or policyname ilike '%pdf%')
  loop execute format('drop policy %I on storage.objects',p.policyname); end loop;
end $$;
revoke all on table storage.objects from anon;
grant select, insert, delete on table storage.objects to authenticated;
create policy pms_pdf_storage_staff_read on storage.objects for select to authenticated using (bucket_id='pdf-files' and public.pms_is_active_staff());
create policy pms_pdf_storage_staff_upload on storage.objects for insert to authenticated with check (bucket_id='pdf-files' and public.pms_is_active_staff() and lower(storage.extension(name))='pdf');
create policy pms_pdf_storage_admin_delete on storage.objects for delete to authenticated using (bucket_id='pdf-files' and public.pms_is_admin());

commit;

-- Staff account provisioning:
-- 1) Admin creates/invites a user in Supabase Dashboard > Authentication > Users.
-- 2) Insert the new Auth user's id/email into pms_staff_profiles as role='staff'.
--    Example (replace UUID and email with the actual Auth user values):
-- insert into public.pms_staff_profiles(id,email,display_name,role,active)
-- values ('AUTH-USER-UUID','staff@example.com','Staff Name','staff',true);
-- Admin profile changes are restricted by RLS. Use the SQL Editor as project owner.
