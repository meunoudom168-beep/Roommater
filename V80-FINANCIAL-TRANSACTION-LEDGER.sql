-- LYNNAYA OUDOM PMS/POS V80 — PERMANENT FINANCIAL TRANSACTION LEDGER
-- ADDITIVE ONLY: does not alter or delete existing reservations, folios, POS sales,
-- payments, operational snapshots, staff profiles, or prior accounting records.
-- Prerequisite: run V79-OPERATIONS-FOUNDATION.sql so the property/role helper exists.
-- Run once in Supabase SQL Editor before deploying the V80 application.

begin;

create table if not exists public.pms_financial_transactions (
  id uuid primary key default gen_random_uuid(),
  property_id text not null,
  source_transaction_id text not null,
  transaction_type text not null,
  reference text not null,
  business_date date not null,
  payload jsonb not null default '{}'::jsonb,
  status text not null default 'posted' check (status in ('posted','voided')),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  unique (property_id, source_transaction_id)
);

create table if not exists public.pms_financial_journal_lines (
  id uuid primary key default gen_random_uuid(),
  transaction_id uuid not null references public.pms_financial_transactions(id) on delete restrict,
  property_id text not null,
  line_number integer not null,
  account_code text not null,
  debit numeric(14,2) not null default 0 check (debit >= 0),
  credit numeric(14,2) not null default 0 check (credit >= 0),
  description text not null default '',
  created_at timestamptz not null default now(),
  unique (transaction_id, line_number),
  check (not (debit > 0 and credit > 0)),
  check (debit > 0 or credit > 0)
);

create index if not exists pms_financial_transactions_property_date_idx
  on public.pms_financial_transactions(property_id, business_date desc, created_at desc);
create index if not exists pms_financial_journal_lines_property_idx
  on public.pms_financial_journal_lines(property_id, transaction_id);

alter table public.pms_financial_transactions enable row level security;
alter table public.pms_financial_journal_lines enable row level security;
revoke all on public.pms_financial_transactions from anon, authenticated;
revoke all on public.pms_financial_journal_lines from anon, authenticated;
grant select on public.pms_financial_transactions, public.pms_financial_journal_lines to authenticated;

drop policy if exists pms_financial_transactions_read on public.pms_financial_transactions;
create policy pms_financial_transactions_read on public.pms_financial_transactions
  for select to authenticated
  using (public.pms_v79_has_property_access(property_id));

drop policy if exists pms_financial_journal_lines_read on public.pms_financial_journal_lines;
create policy pms_financial_journal_lines_read on public.pms_financial_journal_lines
  for select to authenticated
  using (public.pms_v79_has_property_access(property_id));

create or replace function public.pms_post_financial_transaction(
  p_property_id text,
  p_source_transaction_id text,
  p_transaction_type text,
  p_reference text,
  p_business_date date,
  p_payload jsonb,
  p_lines jsonb
) returns uuid
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_allowed boolean := false;
  v_id uuid;
  v_existing_payload jsonb;
  v_debits numeric(14,2);
  v_credits numeric(14,2);
  v_count integer;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;
  if nullif(trim(p_property_id), '') is null
     or nullif(trim(p_source_transaction_id), '') is null
     or nullif(trim(p_transaction_type), '') is null
     or nullif(trim(p_reference), '') is null
     or p_business_date is null
     or p_payload is null
     or jsonb_typeof(p_lines) <> 'array' then
    raise exception 'Required transaction fields are missing';
  end if;

  -- Resolve the V79 property/role helper dynamically so this migration can be
  -- installed before app traffic, while still failing closed if V79 is absent.
  if to_regprocedure('public.pms_v79_can_operate_pos(text)') is null then
    raise exception 'Missing V79 role helper. Run V79-OPERATIONS-FOUNDATION.sql first.';
  end if;
  execute 'select public.pms_v79_can_operate_pos($1)' into v_allowed using p_property_id;
  if not coalesce(v_allowed, false) then
    raise exception 'Staff member is not authorized to post financial transactions for this property';
  end if;

  perform pg_advisory_xact_lock(hashtextextended(p_property_id || ':' || p_source_transaction_id, 0));

  select coalesce(sum((x->>'debit')::numeric),0),
         coalesce(sum((x->>'credit')::numeric),0),
         count(*)
    into v_debits, v_credits, v_count
    from jsonb_array_elements(p_lines) x;
  if v_count < 2 or v_debits <= 0 or v_debits <> v_credits then
    raise exception 'Journal is not balanced: debit %, credit %', v_debits, v_credits;
  end if;
  if exists (
    select 1 from jsonb_array_elements(p_lines) x
    where nullif(trim(x->>'account_code'),'') is null
       or coalesce((x->>'debit')::numeric,0) < 0
       or coalesce((x->>'credit')::numeric,0) < 0
       or (coalesce((x->>'debit')::numeric,0) > 0 and coalesce((x->>'credit')::numeric,0) > 0)
       or (coalesce((x->>'debit')::numeric,0) = 0 and coalesce((x->>'credit')::numeric,0) = 0)
  ) then
    raise exception 'Invalid journal line';
  end if;

  -- Idempotency: retries with the same source id return the original posting;
  -- a different payload under the same id is rejected, never double-posted.
  select id, payload into v_id, v_existing_payload
    from public.pms_financial_transactions
   where property_id = p_property_id and source_transaction_id = p_source_transaction_id
   for update;
  if v_id is not null then
    if v_existing_payload->>'invoiceNumber' is distinct from p_payload->>'invoiceNumber'
       or v_existing_payload->>'debit' is distinct from p_payload->>'debit'
       or v_existing_payload->>'paymentMethod' is distinct from p_payload->>'paymentMethod'
       or v_existing_payload->'posItems' is distinct from p_payload->'posItems' then
      raise exception 'Duplicate source transaction id has different sale details';
    end if;
    return v_id;
  end if;

  insert into public.pms_financial_transactions
    (property_id, source_transaction_id, transaction_type, reference, business_date, payload, created_by)
  values
    (p_property_id, p_source_transaction_id, p_transaction_type, p_reference, p_business_date, p_payload, auth.uid())
  returning id into v_id;

  insert into public.pms_financial_journal_lines
    (transaction_id, property_id, line_number, account_code, debit, credit, description)
  select v_id, p_property_id, ordinality::integer,
         x->>'account_code', coalesce((x->>'debit')::numeric,0),
         coalesce((x->>'credit')::numeric,0), coalesce(x->>'description','')
    from jsonb_array_elements(p_lines) with ordinality as t(x, ordinality);

  return v_id;
end;
$$;

revoke all on function public.pms_post_financial_transaction(text,text,text,text,date,jsonb,jsonb) from public, anon;
grant execute on function public.pms_post_financial_transaction(text,text,text,text,date,jsonb,jsonb) to authenticated;

commit;
