-- LYNNAYA OUDOM PMS/POS V79 — ADDITIVE OPERATIONS FOUNDATION
-- Run only after backing up the Supabase project.
-- This migration is additive: it does not delete or rewrite reservations,
-- folios, postings, payments, POS sales, room configurations, or audit history.
--
-- This creates secure data structures for outlet configuration, cashier shifts,
-- automation rules, notifications, audit events and sync-conflict tracking.
-- The V79 application workflows must be wired and tested before these tables
-- are used operationally. Scheduled delivery still requires a trusted server
-- scheduler/Edge Function; a browser tab cannot guarantee background execution.

begin;

-- Expand staff roles while preserving existing profile rows and role values.
alter table public.pms_staff_profiles
  add column if not exists property_id text;

alter table public.pms_staff_profiles
  drop constraint if exists pms_staff_profiles_role_check;

alter table public.pms_staff_profiles
  add constraint pms_staff_profiles_role_check
  check (role in ('main_admin','admin','manager','reception','housekeeping','cashier','staff'));

-- Existing "admin" profiles remain admin. Do not silently promote or demote users.
create table if not exists public.pms_v79_staff_property_access (
  staff_user_id uuid not null references auth.users(id) on delete cascade,
  property_id text not null,
  granted_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  primary key (staff_user_id, property_id)
);

alter table public.pms_v79_staff_property_access enable row level security;
revoke all on public.pms_v79_staff_property_access from anon;
grant select, insert, update, delete on public.pms_v79_staff_property_access to authenticated;

create or replace function public.pms_v79_has_property_access(p_property_id text)
returns boolean
language sql stable security definer
set search_path = public, auth
as $$
  select exists (
    select 1
    from public.pms_staff_profiles p
    where p.id = auth.uid()
      and p.active = true
      and (
        p.role = 'main_admin'
        or p.property_id = p_property_id
        or exists (
          select 1 from public.pms_v79_staff_property_access a
          where a.staff_user_id = p.id and a.property_id = p_property_id
        )
      )
  );
$$;

create or replace function public.pms_v79_can_manage(p_property_id text)
returns boolean
language sql stable security definer
set search_path = public, auth
as $$
  select public.pms_v79_has_property_access(p_property_id)
    and exists (
      select 1 from public.pms_staff_profiles p
      where p.id = auth.uid() and p.active = true
        and p.role in ('main_admin','admin','manager')
    );
$$;

create or replace function public.pms_v79_can_operate_pos(p_property_id text)
returns boolean
language sql stable security definer
set search_path = public, auth
as $$
  select public.pms_v79_has_property_access(p_property_id)
    and exists (
      select 1 from public.pms_staff_profiles p
      where p.id = auth.uid() and p.active = true
        and p.role in ('main_admin','admin','manager','reception','cashier')
    );
$$;

revoke all on function public.pms_v79_has_property_access(text) from public;
revoke all on function public.pms_v79_can_manage(text) from public;
revoke all on function public.pms_v79_can_operate_pos(text) from public;
grant execute on function public.pms_v79_has_property_access(text) to authenticated;
grant execute on function public.pms_v79_can_manage(text) to authenticated;
grant execute on function public.pms_v79_can_operate_pos(text) to authenticated;

-- Property-scoped outlet master.
create table if not exists public.pms_v79_outlets (
  id uuid primary key default gen_random_uuid(),
  property_id text not null,
  outlet_code text not null,
  outlet_name text not null,
  active boolean not null default true,
  settings jsonb not null default '{}'::jsonb,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (property_id, outlet_code)
);

-- Cashier shift sessions with opening/closing float and variance.
create table if not exists public.pms_v79_cashier_shifts (
  id uuid primary key default gen_random_uuid(),
  property_id text not null,
  outlet_id uuid references public.pms_v79_outlets(id) on delete set null,
  cashier_user_id uuid not null references auth.users(id),
  shift_label text not null default 'Unassigned Shift',
  status text not null default 'open' check (status in ('open','closed','review_required')),
  opened_at timestamptz not null default now(),
  opening_cash numeric(14,2) not null default 0,
  closed_at timestamptz,
  expected_cash numeric(14,2),
  counted_cash numeric(14,2),
  cash_variance numeric(14,2),
  close_notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Automation definitions are configuration only; execution is server-side.
create table if not exists public.pms_v79_automation_rules (
  id uuid primary key default gen_random_uuid(),
  property_id text not null,
  rule_name text not null,
  event_type text not null,
  schedule_config jsonb not null default '{}'::jsonb,
  delivery_channels jsonb not null default '[]'::jsonb,
  active boolean not null default false,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.pms_v79_notifications (
  id uuid primary key default gen_random_uuid(),
  property_id text not null,
  recipient_user_id uuid references auth.users(id) on delete cascade,
  event_type text not null,
  title text not null,
  message text not null default '',
  payload jsonb not null default '{}'::jsonb,
  read_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.pms_v79_audit_events (
  id uuid primary key default gen_random_uuid(),
  property_id text not null,
  actor_user_id uuid references auth.users(id) on delete set null,
  event_type text not null,
  entity_type text,
  entity_id text,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create table if not exists public.pms_v79_sync_conflicts (
  id uuid primary key default gen_random_uuid(),
  property_id text not null,
  storage_key text not null,
  local_revision text,
  cloud_revision text,
  local_snapshot jsonb,
  cloud_snapshot jsonb,
  status text not null default 'pending' check (status in ('pending','local_kept','cloud_kept','merged','dismissed')),
  detected_by uuid references auth.users(id) on delete set null,
  resolved_by uuid references auth.users(id) on delete set null,
  resolution_note text,
  created_at timestamptz not null default now(),
  resolved_at timestamptz
);

-- RLS and grants for all V79 tables.
do $$
declare t text;
begin
  foreach t in array array[
    'pms_v79_outlets',
    'pms_v79_cashier_shifts',
    'pms_v79_automation_rules',
    'pms_v79_notifications',
    'pms_v79_audit_events',
    'pms_v79_sync_conflicts'
  ] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon', t);
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
  end loop;
end $$;

-- Staff-property assignment: managers can administer access within properties
-- they manage; users can read their own assignments.
drop policy if exists pms_v79_access_read on public.pms_v79_staff_property_access;
create policy pms_v79_access_read on public.pms_v79_staff_property_access
for select to authenticated
using (
  staff_user_id = auth.uid()
  or public.pms_v79_can_manage(property_id)
);

drop policy if exists pms_v79_access_manage on public.pms_v79_staff_property_access;
create policy pms_v79_access_manage on public.pms_v79_staff_property_access
for all to authenticated
using (public.pms_v79_can_manage(property_id))
with check (public.pms_v79_can_manage(property_id));

-- Outlets: managers configure; all assigned staff may read.
drop policy if exists pms_v79_outlets_read on public.pms_v79_outlets;
create policy pms_v79_outlets_read on public.pms_v79_outlets
for select to authenticated using (public.pms_v79_has_property_access(property_id));
drop policy if exists pms_v79_outlets_manage on public.pms_v79_outlets;
create policy pms_v79_outlets_manage on public.pms_v79_outlets
for all to authenticated using (public.pms_v79_can_manage(property_id))
with check (public.pms_v79_can_manage(property_id));

-- Cashier shifts: POS-capable staff may create/read; own cashier may update
-- their open shift; managers can review and close any shift in their property.
drop policy if exists pms_v79_shifts_read on public.pms_v79_cashier_shifts;
create policy pms_v79_shifts_read on public.pms_v79_cashier_shifts
for select to authenticated using (public.pms_v79_has_property_access(property_id));
drop policy if exists pms_v79_shifts_insert on public.pms_v79_cashier_shifts;
create policy pms_v79_shifts_insert on public.pms_v79_cashier_shifts
for insert to authenticated with check (
  public.pms_v79_can_operate_pos(property_id)
  and cashier_user_id = auth.uid()
);
drop policy if exists pms_v79_shifts_update on public.pms_v79_cashier_shifts;
create policy pms_v79_shifts_update on public.pms_v79_cashier_shifts
for update to authenticated
using (
  public.pms_v79_can_manage(property_id)
  or (cashier_user_id = auth.uid() and status = 'open' and public.pms_v79_can_operate_pos(property_id))
)
with check (public.pms_v79_can_operate_pos(property_id));

-- Automation: managers only.
drop policy if exists pms_v79_automation_manage on public.pms_v79_automation_rules;
create policy pms_v79_automation_manage on public.pms_v79_automation_rules
for all to authenticated using (public.pms_v79_can_manage(property_id))
with check (public.pms_v79_can_manage(property_id));

-- Notifications: recipient reads/updates own; managers may create and review.
drop policy if exists pms_v79_notifications_read on public.pms_v79_notifications;
create policy pms_v79_notifications_read on public.pms_v79_notifications
for select to authenticated using (
  public.pms_v79_has_property_access(property_id)
  and (recipient_user_id = auth.uid() or public.pms_v79_can_manage(property_id))
);
drop policy if exists pms_v79_notifications_insert on public.pms_v79_notifications;
create policy pms_v79_notifications_insert on public.pms_v79_notifications
for insert to authenticated with check (public.pms_v79_can_manage(property_id));
drop policy if exists pms_v79_notifications_update on public.pms_v79_notifications;
create policy pms_v79_notifications_update on public.pms_v79_notifications
for update to authenticated using (
  recipient_user_id = auth.uid() and public.pms_v79_has_property_access(property_id)
) with check (
  recipient_user_id = auth.uid() and public.pms_v79_has_property_access(property_id)
);

-- Audit events: staff can append; managers can read property history.
drop policy if exists pms_v79_audit_insert on public.pms_v79_audit_events;
create policy pms_v79_audit_insert on public.pms_v79_audit_events
for insert to authenticated with check (
  public.pms_v79_has_property_access(property_id)
  and actor_user_id = auth.uid()
);
drop policy if exists pms_v79_audit_read on public.pms_v79_audit_events;
create policy pms_v79_audit_read on public.pms_v79_audit_events
for select to authenticated using (public.pms_v79_can_manage(property_id));

-- Sync conflicts: assigned staff can report/read; manager resolves.
drop policy if exists pms_v79_conflicts_read on public.pms_v79_sync_conflicts;
create policy pms_v79_conflicts_read on public.pms_v79_sync_conflicts
for select to authenticated using (public.pms_v79_has_property_access(property_id));
drop policy if exists pms_v79_conflicts_insert on public.pms_v79_sync_conflicts;
create policy pms_v79_conflicts_insert on public.pms_v79_sync_conflicts
for insert to authenticated with check (
  public.pms_v79_has_property_access(property_id)
  and detected_by = auth.uid()
);
drop policy if exists pms_v79_conflicts_update on public.pms_v79_sync_conflicts;
create policy pms_v79_conflicts_update on public.pms_v79_sync_conflicts
for update to authenticated using (public.pms_v79_can_manage(property_id))
with check (public.pms_v79_can_manage(property_id));

create index if not exists pms_v79_shifts_property_status_idx
  on public.pms_v79_cashier_shifts(property_id, status, opened_at desc);
create index if not exists pms_v79_notifications_recipient_idx
  on public.pms_v79_notifications(recipient_user_id, created_at desc);
create index if not exists pms_v79_audit_property_created_idx
  on public.pms_v79_audit_events(property_id, created_at desc);
create index if not exists pms_v79_conflicts_property_status_idx
  on public.pms_v79_sync_conflicts(property_id, status, created_at desc);

commit;
