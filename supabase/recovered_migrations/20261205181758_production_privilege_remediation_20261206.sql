-- RECOVERED SOURCE ARCHIVE — DO NOT REPLAY
-- Production migration record: 20261205181758
-- Remote migration name: production_privilege_remediation_20261206
-- Recovered from the production Supabase migration ledger on 2026-12-07.
-- This file is archival evidence only. The migration has already been applied
-- in PRODUCTION. It is intentionally stored under supabase/recovered_migrations/
-- and must never be copied into the active migration replay path or reapplied.

-- Forward-only production privilege remediation.
-- Same candidate tested on Staging (migration version 20261205162420).
-- Scope limited to the reviewed P0 findings: exam_attempts anon SELECT,
-- profiles client DELETE, questions client TRUNCATE, payment_orders SELECT allowlist.

revoke select on table public.exam_attempts from anon;
do $$
declare c record;
begin
  for c in
    select column_name from information_schema.columns
    where table_schema='public' and table_name='exam_attempts'
  loop
    execute format(
      'revoke select (%I) on table public.exam_attempts from anon',
      c.column_name
    );
  end loop;
end
$$;

revoke delete on table public.profiles from anon, authenticated;
revoke truncate on table public.questions from anon, authenticated;

revoke select on table public.payment_orders from anon, authenticated;
do $$
declare c record;
begin
  for c in
    select column_name from information_schema.columns
    where table_schema='public' and table_name='payment_orders'
  loop
    execute format(
      'revoke select (%I) on table public.payment_orders from anon, authenticated',
      c.column_name
    );
  end loop;
end
$$;

grant select (
  id, user_id, order_id, package_id, amount, status, created_at, paid_at
) on table public.payment_orders to authenticated;

do $$
declare c record;
begin
  if has_table_privilege('anon','public.exam_attempts','SELECT') then
    raise exception 'anon SELECT remains on exam_attempts';
  end if;
  for c in
    select column_name from information_schema.columns
    where table_schema='public' and table_name='exam_attempts'
  loop
    if has_column_privilege('anon','public.exam_attempts',c.column_name,'SELECT') then
      raise exception 'anon SELECT remains on exam_attempts.%', c.column_name;
    end if;
  end loop;

  if has_table_privilege('anon','public.profiles','DELETE')
     or has_table_privilege('authenticated','public.profiles','DELETE') then
    raise exception 'client DELETE remains on profiles';
  end if;

  if has_table_privilege('anon','public.questions','TRUNCATE')
     or has_table_privilege('authenticated','public.questions','TRUNCATE') then
    raise exception 'client TRUNCATE remains on questions';
  end if;

  if has_table_privilege('anon','public.payment_orders','SELECT')
     or has_table_privilege('authenticated','public.payment_orders','SELECT') then
    raise exception 'table-level SELECT remains on payment_orders';
  end if;

  for c in
    select column_name from information_schema.columns
    where table_schema='public' and table_name='payment_orders'
  loop
    if c.column_name in ('id','user_id','order_id','package_id','amount','status','created_at','paid_at') then
      if not has_column_privilege('authenticated','public.payment_orders',c.column_name,'SELECT') then
        raise exception 'required payment SELECT missing: %', c.column_name;
      end if;
    else
      if has_column_privilege('anon','public.payment_orders',c.column_name,'SELECT')
         or has_column_privilege('authenticated','public.payment_orders',c.column_name,'SELECT') then
        raise exception 'non-allowlisted payment column readable: %', c.column_name;
      end if;
    end if;
    if has_column_privilege('anon','public.payment_orders',c.column_name,'SELECT') then
      raise exception 'anon can read payment column: %', c.column_name;
    end if;
  end loop;

  if not has_table_privilege('authenticated','public.profiles','SELECT')
     or not has_table_privilege('authenticated','public.profiles','INSERT')
     or not has_table_privilege('authenticated','public.profiles','UPDATE') then
    raise exception 'profile self-service grants unexpectedly removed';
  end if;
  if not has_table_privilege('authenticated','public.exam_attempts','SELECT') then
    raise exception 'authenticated attempt SELECT unexpectedly removed';
  end if;
  if not has_column_privilege('anon','public.questions','question','SELECT')
     or not has_column_privilege('authenticated','public.questions','question','SELECT') then
    raise exception 'safe question SELECT grant missing';
  end if;
  if not has_table_privilege('authenticated','public.questions','INSERT')
     or not has_table_privilege('authenticated','public.questions','UPDATE')
     or not has_table_privilege('authenticated','public.questions','DELETE') then
    raise exception 'admin question CRUD grants unexpectedly removed';
  end if;
end
$$;
