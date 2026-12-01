-- P1 SECURITY HARDENING REVIEW — NOT A PRODUCTION MIGRATION.
-- This is a staging-only review script. It deliberately ROLLS BACK at the end.
-- Do not execute against production. Do not convert to COMMIT until:
-- (1) migration history is fully reconciled, (2) app CRUD flows are tested,
-- (3) Master Chat separately approves schema/security rollout.
--
-- Scope:
--   * Remove unnecessary anon write/administer privileges.
--   * Keep candidate SELECT access controlled by existing RLS and column grants.
--   * Keep authenticated admin CRUD for questions/materials (RLS remains admin-only).
--   * Remove direct candidate writes to exam attempts and subscription/payment records;
--     student exam submission remains through SECURITY DEFINER RPC.
--   * Pin SECURITY DEFINER search_path to empty; function bodies already schema-qualify
--     application/auth objects.
--
-- NOTE: This script does not create OTP tables, change policies, or enable OTP.
-- OTP remains a separate, un-applied migration and requires Master Chat approval.

begin;

-- No anonymous writes or table-administration privileges on application data.
revoke insert, update, delete, truncate, references, trigger
  on table public.questions, public.learning_materials
  from anon;

revoke all privileges
  on table public.profiles, public.exam_attempts, public.payment_orders, public.user_subscriptions
  from anon;

-- Table-level REVOKE does not remove independent column-level grants.
-- Remove anonymous column DML on all reviewed tables, and remove all anonymous
-- column SELECT on participant-private tables. Keep published content SELECT
-- paths on questions/materials; RLS and existing safe-column grants still apply.
do $$
declare
  r record;
begin
  for r in
    select table_name,
           string_agg(format('%I', column_name), ', ' order by ordinal_position) as cols
    from information_schema.columns
    where table_schema = 'public'
      and table_name in (
        'questions','learning_materials','profiles','exam_attempts',
        'payment_orders','user_subscriptions'
      )
    group by table_name
  loop
    if r.table_name in ('questions','learning_materials') then
      execute format(
        'revoke insert (%1$s), update (%1$s), references (%1$s) on table public.%2$I from anon',
        r.cols, r.table_name
      );
    else
      execute format(
        'revoke select (%1$s), insert (%1$s), update (%1$s), references (%1$s) on table public.%2$I from anon',
        r.cols, r.table_name
      );
    end if;
  end loop;
end $$;

-- Questions/materials: authenticated admin CRUD remains available through existing
-- RLS policies ("Admins manage questions" / "Admins manage materials").
-- Remove privileges not required for ordinary CRUD.
revoke truncate, references, trigger
  on table public.questions, public.learning_materials
  from authenticated;

-- Profiles: preserve SELECT/INSERT/UPDATE for own profile and admin SELECT under RLS.
revoke delete, truncate, references, trigger
  on table public.profiles
  from authenticated;

-- Exam attempts: preserve SELECT (own attempts and admin view under RLS).
-- Inserts continue through submit_exam_attempt(); updates/deletes are not client operations.
revoke insert, update, delete, truncate, references, trigger
  on table public.exam_attempts
  from authenticated;

-- Payment/subscription records are read-only to clients; server-side payment processing
-- must use service_role / controlled backend RPC only.
revoke insert, update, delete, truncate, references, trigger
  on table public.payment_orders, public.user_subscriptions
  from authenticated;

-- Remove authenticated column-level write grants where table-level writes are revoked.
-- Preserve authenticated SELECT of a participant's own attempt/order/subscription.
do $$
declare
  r record;
begin
  for r in
    select table_name,
           string_agg(format('%I', column_name), ', ' order by ordinal_position) as cols
    from information_schema.columns
    where table_schema = 'public'
      and table_name in ('questions','learning_materials','profiles','exam_attempts','payment_orders','user_subscriptions')
    group by table_name
  loop
    if r.table_name in ('questions','learning_materials','profiles') then
      execute format(
        'revoke references (%1$s) on table public.%2$I from authenticated',
        r.cols, r.table_name
      );
    elsif r.table_name in ('exam_attempts','payment_orders','user_subscriptions') then
      execute format(
        'revoke insert (%1$s), update (%1$s), references (%1$s) on table public.%2$I from authenticated',
        r.cols, r.table_name
      );
    end if;
  end loop;
end $$;

-- Restrict payment order reads to fields used by the transaction list. The raw provider
-- payload is intentionally server-only; revoke table-wide SELECT before column grants.
revoke select on table public.payment_orders from authenticated;
grant select (id, user_id, order_id, package_id, amount, status, created_at, paid_at)
  on table public.payment_orders to authenticated;
revoke select (provider_payload) on table public.payment_orders from anon, authenticated;

-- Keep all SECURITY DEFINER functions out of public/temporary schemas during resolution.
-- Each function body uses schema-qualified references to public/auth objects.
alter function public.apply_payment_notification(text, text, jsonb) set search_path = '';
alter function public.get_admin_questions() set search_path = '';
alter function public.get_exam_review(uuid) set search_path = '';
alter function public.get_leaderboard() set search_path = '';
alter function public.handle_new_user() set search_path = '';
alter function public.record_exam_daily_activity() set search_path = '';
alter function public.submit_exam_attempt(text, text, jsonb, integer) set search_path = '';
-- admin_list_students(text,integer,integer) already has search_path = ''.

-- Guardrails: fail the review transaction if unexpected direct-write grants remain.
do $$
declare
  v_bad integer;
begin
  select count(*) into v_bad
  from (
    select 'anon'::text as grantee, c.oid, p.privilege
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    cross join (values ('INSERT'),('UPDATE'),('DELETE'),('TRUNCATE'),('REFERENCES'),('TRIGGER')) p(privilege)
    where n.nspname = 'public'
      and c.relname in ('questions','learning_materials','profiles','exam_attempts','payment_orders','user_subscriptions')
      and has_table_privilege('anon', c.oid, p.privilege)
    union all
    select 'authenticated', c.oid, p.privilege
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    cross join (values ('TRUNCATE'),('REFERENCES'),('TRIGGER')) p(privilege)
    where n.nspname = 'public'
      and c.relname in ('questions','learning_materials','profiles','exam_attempts','payment_orders','user_subscriptions')
      and has_table_privilege('authenticated', c.oid, p.privilege)
    union all
    select 'authenticated', c.oid, p.privilege
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    cross join (values ('INSERT'),('UPDATE'),('DELETE')) p(privilege)
    where n.nspname = 'public'
      and c.relname in ('exam_attempts','payment_orders','user_subscriptions')
      and has_table_privilege('authenticated', c.oid, p.privilege)
  ) remaining;
  if v_bad <> 0 then
    raise exception 'P1 privilege review failed: % unexpected table privileges remain', v_bad;
  end if;

  if has_column_privilege('anon','public.questions','correct_answer','INSERT')
     or has_column_privilege('anon','public.questions','correct_answer','UPDATE')
     or has_column_privilege('anon','public.questions','explanation','INSERT')
     or has_column_privilege('anon','public.questions','option_scores','UPDATE')
     or has_column_privilege('anon','public.exam_attempts','answers','SELECT')
     or has_column_privilege('anon','public.payment_orders','provider_payload','SELECT')
     or has_column_privilege('authenticated','public.exam_attempts','answers','INSERT')
     or has_column_privilege('authenticated','public.payment_orders','provider_payload','SELECT')
     or not has_column_privilege('authenticated','public.payment_orders','order_id','SELECT')
     or has_column_privilege('authenticated','public.user_subscriptions','status','UPDATE')
     or has_column_privilege('authenticated','public.questions','correct_answer','SELECT') then
    raise exception 'P1 privilege review failed: unexpected column privilege remains';
  end if;

  select count(*) into v_bad
  from information_schema.column_privileges
  where table_schema = 'public'
    and table_name in (
      'questions','learning_materials','profiles','exam_attempts',
      'payment_orders','user_subscriptions'
    )
    and grantee = 'anon'
    and privilege_type in ('INSERT','UPDATE','REFERENCES');
  if v_bad <> 0 then
    raise exception 'P1 privilege review failed: % anonymous column write/reference grants remain', v_bad;
  end if;

  select count(*) into v_bad
  from information_schema.column_privileges
  where table_schema = 'public'
    and table_name in ('exam_attempts','payment_orders','user_subscriptions')
    and grantee = 'authenticated'
    and privilege_type in ('INSERT','UPDATE','REFERENCES');
  if v_bad <> 0 then
    raise exception 'P1 privilege review failed: % authenticated direct-write column grants remain', v_bad;
  end if;
end $$;

-- Verify search_path hardening inside this transaction.
do $$
declare
  v_bad integer;
begin
  select count(*) into v_bad
  from pg_proc p
  join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public'
    and p.prosecdef
    and p.proname in (
      'apply_payment_notification','get_admin_questions','get_exam_review',
      'get_leaderboard','handle_new_user','record_exam_daily_activity',
      'submit_exam_attempt','admin_list_students'
    )
    and coalesce(array_to_string(p.proconfig, ','), '') not like '%search_path=""%';
  if v_bad <> 0 then
    raise exception 'P1 search_path review failed: % SECURITY DEFINER functions are not pinned', v_bad;
  end if;
end $$;

-- Deliberately no persistent change. Use only in a disposable/staging database.
rollback;
