-- 20261205162420_candidate_production_privilege_remediation
-- Forward-only candidate. Validated on staging only.
-- Do not apply to production without explicit Master Chat approval.
-- This migration does not alter RLS policies, functions, RPC signatures, or app contracts.

-- Remove anon table/column SELECT paths to participant attempts.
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

-- Profiles are self-service read/insert/update only; client deletion is unsupported.
revoke delete on table public.profiles from anon, authenticated;

-- TRUNCATE is never a client operation on the question bank.
revoke truncate on table public.questions from anon, authenticated;

-- Payment reads: retain exactly the columns used by the admin transaction view.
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

-- Fail closed if any forbidden privilege survives or required UI grants are lost.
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
