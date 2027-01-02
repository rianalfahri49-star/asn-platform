-- P1 SECURITY HARDENING REVIEW — STAGING ONLY; NOT A PRODUCTION MIGRATION.
-- Execute only in a dedicated non-production database after staging approval.
-- This script is transaction-wrapped and deliberately ends with ROLLBACK.
-- It is a validation proposal, not a replacement for recovered historical migrations.

begin;

-- The seven application tables reviewed:
-- questions, learning_materials, profiles, exam_attempts, payment_orders,
-- user_subscriptions, user_study_activity.
--
-- anon may read only the existing published/free question and material rows.
-- All other participant/private tables remain inaccessible to anon.
revoke insert, update, delete, truncate, references, trigger
  on table public.questions, public.learning_materials
  from anon;

revoke all privileges
  on table public.profiles, public.exam_attempts, public.payment_orders,
           public.user_subscriptions, public.user_study_activity
  from anon;

-- Remove independent column-level grants as table REVOKE does not clear them.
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
        'payment_orders','user_subscriptions','user_study_activity'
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

-- Authenticated participants may retain own-row reads. Question/material CRUD remains
-- available only through existing admin RLS policies (which the OTP migration hardens).
revoke truncate, references, trigger
  on table public.questions, public.learning_materials, public.profiles,
           public.exam_attempts, public.payment_orders, public.user_subscriptions,
           public.user_study_activity
  from authenticated;

revoke delete on table public.profiles from authenticated;

-- Candidate attempts, payment orders, subscriptions and study activity are read-only
-- from client roles. Exam submission and study activity writes remain controlled by RPC/trigger.
revoke insert, update, delete
  on table public.exam_attempts, public.payment_orders, public.user_subscriptions,
           public.user_study_activity
  from authenticated;

-- Remove independent authenticated column-level REFERENCES and write grants for tables
-- whose table-level write privileges were removed.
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
        'payment_orders','user_subscriptions','user_study_activity'
      )
    group by table_name
  loop
    if r.table_name in ('questions','learning_materials','profiles') then
      execute format(
        'revoke references (%1$s) on table public.%2$I from authenticated',
        r.cols, r.table_name
      );
    else
      execute format(
        'revoke insert (%1$s), update (%1$s), references (%1$s) on table public.%2$I from authenticated',
        r.cols, r.table_name
      );
    end if;
  end loop;
end $$;

-- Explicitly clear BOTH table-level and every column-level SELECT grant on payment_orders.
-- Then restore only the eight columns actually selected by app/admin/data-view.tsx.
revoke select on table public.payment_orders from anon, authenticated;
do $$
declare
  v_cols text;
begin
  select string_agg(format('%I', column_name), ', ' order by ordinal_position)
    into v_cols
  from information_schema.columns
  where table_schema = 'public' and table_name = 'payment_orders';

  if v_cols is not null then
    execute format(
      'revoke select (%s) on table public.payment_orders from anon, authenticated',
      v_cols
    );
  end if;
end $$;

grant select (id, user_id, order_id, package_id, amount, status, created_at, paid_at)
  on table public.payment_orders to authenticated;

-- Pin every application-owned SECURITY DEFINER function to an empty search_path.
-- All application relations/auth helpers in their bodies are schema-qualified.
alter function public.admin_list_students(text, integer, integer) set search_path = '';
alter function public.apply_payment_notification(text, text, jsonb) set search_path = '';
alter function public.get_admin_questions() set search_path = '';
alter function public.get_exam_review(uuid) set search_path = '';
alter function public.get_leaderboard() set search_path = '';
alter function public.handle_new_user() set search_path = '';
alter function public.record_exam_daily_activity() set search_path = '';
alter function public.submit_exam_attempt(text, text, jsonb, integer) set search_path = '';

-- When the staged OTP migration is installed, harden its helper/RPCs as well.
do $$
begin
  if to_regprocedure('private.is_admin_email_otp_verified()') is not null then
    alter function private.is_admin_email_otp_verified() set search_path = '';
  end if;
  if to_regprocedure('public.admin_create_email_otp_challenge(uuid,uuid,text)') is not null then
    alter function public.admin_create_email_otp_challenge(uuid,uuid,text) set search_path = '';
  end if;
  if to_regprocedure('public.admin_increment_email_otp_attempt(uuid)') is not null then
    alter function public.admin_increment_email_otp_attempt(uuid) set search_path = '';
  end if;
end $$;

-- Assertions: anon has no table-level writes/admin privileges on any of the seven tables.
do $$
declare
  v_bad integer;
begin
  select count(*) into v_bad
  from pg_class c
  join pg_namespace n on n.oid = c.relnamespace
  cross join (values ('INSERT'),('UPDATE'),('DELETE'),('TRUNCATE'),('REFERENCES'),('TRIGGER')) p(privilege)
  where n.nspname = 'public'
    and c.relname in (
      'questions','learning_materials','profiles','exam_attempts',
      'payment_orders','user_subscriptions','user_study_activity'
    )
    and has_table_privilege('anon', c.oid, p.privilege);
  if v_bad <> 0 then
    raise exception 'P1 privilege review failed: % anonymous table write/admin grants remain', v_bad;
  end if;

  -- anon has no column-level write/reference grants on any reviewed table.
  select count(*) into v_bad
  from information_schema.column_privileges
  where table_schema = 'public'
    and table_name in (
      'questions','learning_materials','profiles','exam_attempts',
      'payment_orders','user_subscriptions','user_study_activity'
    )
    and grantee = 'anon'
    and privilege_type in ('INSERT','UPDATE','REFERENCES');
  if v_bad <> 0 then
    raise exception 'P1 privilege review failed: % anonymous column write/reference grants remain', v_bad;
  end if;

  -- authenticated has no table-level TRUNCATE/REFERENCES/TRIGGER on reviewed tables.
  select count(*) into v_bad
  from pg_class c
  join pg_namespace n on n.oid = c.relnamespace
  cross join (values ('TRUNCATE'),('REFERENCES'),('TRIGGER')) p(privilege)
  where n.nspname = 'public'
    and c.relname in (
      'questions','learning_materials','profiles','exam_attempts',
      'payment_orders','user_subscriptions','user_study_activity'
    )
    and has_table_privilege('authenticated', c.oid, p.privilege);
  if v_bad <> 0 then
    raise exception 'P1 privilege review failed: % authenticated table admin grants remain', v_bad;
  end if;

  -- authenticated has no direct writes to attempts, payment, subscriptions or activity.
  select count(*) into v_bad
  from pg_class c
  join pg_namespace n on n.oid = c.relnamespace
  cross join (values ('INSERT'),('UPDATE'),('DELETE')) p(privilege)
  where n.nspname = 'public'
    and c.relname in ('exam_attempts','payment_orders','user_subscriptions','user_study_activity')
    and has_table_privilege('authenticated', c.oid, p.privilege);
  if v_bad <> 0 then
    raise exception 'P1 privilege review failed: % authenticated direct-write table grants remain', v_bad;
  end if;

  select count(*) into v_bad
  from information_schema.column_privileges
  where table_schema = 'public'
    and table_name in ('exam_attempts','payment_orders','user_subscriptions','user_study_activity')
    and grantee = 'authenticated'
    and privilege_type in ('INSERT','UPDATE','REFERENCES');
  if v_bad <> 0 then
    raise exception 'P1 privilege review failed: % authenticated direct-write column grants remain', v_bad;
  end if;

  -- Answer keys must never be directly selectable by candidate roles.
  if has_column_privilege('anon','public.questions','correct_answer','SELECT')
     or has_column_privilege('authenticated','public.questions','correct_answer','SELECT')
     or has_column_privilege('anon','public.questions','explanation','SELECT')
     or has_column_privilege('authenticated','public.questions','explanation','SELECT')
     or has_column_privilege('anon','public.questions','option_scores','SELECT')
     or has_column_privilege('authenticated','public.questions','option_scores','SELECT') then
    raise exception 'P1 privilege review failed: question answer-key SELECT grant remains';
  end if;

  -- Anon may neither read nor write selected-answer payloads.
  if has_column_privilege('anon','public.exam_attempts','answers','SELECT')
     or has_column_privilege('anon','public.exam_attempts','answers','INSERT')
     or has_column_privilege('anon','public.exam_attempts','answers','UPDATE')
     or has_column_privilege('anon','public.exam_attempts','answers','REFERENCES') then
    raise exception 'P1 privilege review failed: anonymous exam answers privilege remains';
  end if;

  -- Authenticated can read answers only through own-row RLS; it cannot write them directly.
  if not has_column_privilege('authenticated','public.exam_attempts','answers','SELECT')
     or has_column_privilege('authenticated','public.exam_attempts','answers','INSERT')
     or has_column_privilege('authenticated','public.exam_attempts','answers','UPDATE')
     or has_column_privilege('authenticated','public.exam_attempts','answers','REFERENCES') then
    raise exception 'P1 privilege review failed: authenticated exam answers grants are not least-privilege';
  end if;

  -- Provider payload must be server-only for both client roles.
  if has_column_privilege('anon','public.payment_orders','provider_payload','SELECT')
     or has_column_privilege('anon','public.payment_orders','provider_payload','INSERT')
     or has_column_privilege('anon','public.payment_orders','provider_payload','UPDATE')
     or has_column_privilege('anon','public.payment_orders','provider_payload','REFERENCES')
     or has_column_privilege('authenticated','public.payment_orders','provider_payload','SELECT')
     or has_column_privilege('authenticated','public.payment_orders','provider_payload','INSERT')
     or has_column_privilege('authenticated','public.payment_orders','provider_payload','UPDATE')
     or has_column_privilege('authenticated','public.payment_orders','provider_payload','REFERENCES') then
    raise exception 'P1 privilege review failed: provider_payload client privilege remains';
  end if;

  -- The admin transaction UI selects exactly these eight columns; no SELECT * is used.
  if has_table_privilege('authenticated','public.payment_orders','SELECT')
     or not has_column_privilege('authenticated','public.payment_orders','id','SELECT')
     or not has_column_privilege('authenticated','public.payment_orders','user_id','SELECT')
     or not has_column_privilege('authenticated','public.payment_orders','order_id','SELECT')
     or not has_column_privilege('authenticated','public.payment_orders','package_id','SELECT')
     or not has_column_privilege('authenticated','public.payment_orders','amount','SELECT')
     or not has_column_privilege('authenticated','public.payment_orders','status','SELECT')
     or not has_column_privilege('authenticated','public.payment_orders','created_at','SELECT')
     or not has_column_privilege('authenticated','public.payment_orders','paid_at','SELECT')
     or has_table_privilege('anon','public.payment_orders','SELECT') then
    raise exception 'P1 privilege review failed: payment_orders SELECT grants do not match the allowlist';
  end if;

  select count(*) into v_bad
  from information_schema.column_privileges
  where table_schema = 'public'
    and table_name = 'payment_orders'
    and grantee = 'authenticated'
    and privilege_type = 'SELECT'
    and column_name not in ('id','user_id','order_id','package_id','amount','status','created_at','paid_at');
  if v_bad <> 0 then
    raise exception 'P1 privilege review failed: % unapproved payment_orders SELECT column grants remain', v_bad;
  end if;

  if has_table_privilege('anon','public.user_study_activity','SELECT')
     or not has_table_privilege('authenticated','public.user_study_activity','SELECT') then
    raise exception 'P1 privilege review failed: user_study_activity SELECT policy grants are incorrect';
  end if;

  -- Admin CRUD still needs the table-level question/material DML privileges;
  -- OTP authorization is enforced by RLS, not by SQL grants.
  if not has_table_privilege('authenticated','public.questions','INSERT')
     or not has_table_privilege('authenticated','public.questions','UPDATE')
     or not has_table_privilege('authenticated','public.questions','DELETE')
     or not has_table_privilege('authenticated','public.learning_materials','INSERT')
     or not has_table_privilege('authenticated','public.learning_materials','UPDATE')
     or not has_table_privilege('authenticated','public.learning_materials','DELETE') then
    raise exception 'P1 privilege review failed: authenticated admin CRUD grants were removed';
  end if;
end $$;

-- Assert search_path and EXECUTE grants for every application SECURITY DEFINER function.
do $$
declare
  v_bad integer;
begin
  select count(*) into v_bad
  from pg_proc p
  join pg_namespace n on n.oid = p.pronamespace
  where n.nspname in ('public','private')
    and p.prosecdef
    and coalesce(array_to_string(p.proconfig, ','), '') not like '%search_path=""%';
  if v_bad <> 0 then
    raise exception 'P1 function review failed: % application SECURITY DEFINER functions lack empty search_path', v_bad;
  end if;

  if has_function_privilege('anon','public.admin_list_students(text,integer,integer)','EXECUTE')
     or has_function_privilege('public','public.admin_list_students(text,integer,integer)','EXECUTE')
     or has_function_privilege('anon','public.get_admin_questions()','EXECUTE')
     or has_function_privilege('public','public.get_admin_questions()','EXECUTE')
     or has_function_privilege('anon','public.submit_exam_attempt(text,text,jsonb,integer)','EXECUTE')
     or has_function_privilege('public','public.submit_exam_attempt(text,text,jsonb,integer)','EXECUTE')
     or has_function_privilege('anon','public.get_exam_review(uuid)','EXECUTE')
     or has_function_privilege('public','public.get_exam_review(uuid)','EXECUTE')
     or has_function_privilege('anon','public.apply_payment_notification(text,text,jsonb)','EXECUTE')
     or has_function_privilege('authenticated','public.apply_payment_notification(text,text,jsonb)','EXECUTE')
     or has_function_privilege('public','public.apply_payment_notification(text,text,jsonb)','EXECUTE') then
    raise exception 'P1 function review failed: an application RPC has an unexpected EXECUTE grant';
  end if;

  -- Intentional public endpoint: opt-in leaderboard only.
  if not has_function_privilege('authenticated','public.admin_list_students(text,integer,integer)','EXECUTE')
     or not has_function_privilege('authenticated','public.get_admin_questions()','EXECUTE')
     or not has_function_privilege('authenticated','public.get_exam_review(uuid)','EXECUTE')
     or not has_function_privilege('authenticated','public.submit_exam_attempt(text,text,jsonb,integer)','EXECUTE') then
    raise exception 'P1 function review failed: required authenticated RPC grants are missing';
  end if;

  if not has_function_privilege('service_role','public.apply_payment_notification(text,text,jsonb)','EXECUTE')
     or has_function_privilege('anon','public.handle_new_user()','EXECUTE')
     or has_function_privilege('authenticated','public.handle_new_user()','EXECUTE')
     or has_function_privilege('anon','public.record_exam_daily_activity()','EXECUTE')
     or has_function_privilege('authenticated','public.record_exam_daily_activity()','EXECUTE') then
    raise exception 'P1 function review failed: server-only or trigger function grants are incorrect';
  end if;

  if to_regprocedure('private.is_admin_email_otp_verified()') is not null then
    if has_function_privilege('anon','private.is_admin_email_otp_verified()','EXECUTE')
       or has_function_privilege('public','private.is_admin_email_otp_verified()','EXECUTE')
       or not has_function_privilege('authenticated','private.is_admin_email_otp_verified()','EXECUTE') then
      raise exception 'P1 function review failed: verified-admin helper EXECUTE grants are incorrect';
    end if;
  end if;

  if to_regprocedure('public.admin_create_email_otp_challenge(uuid,uuid,text)') is not null then
    if has_function_privilege('anon','public.admin_create_email_otp_challenge(uuid,uuid,text)','EXECUTE')
       or has_function_privilege('authenticated','public.admin_create_email_otp_challenge(uuid,uuid,text)','EXECUTE')
       or not has_function_privilege('service_role','public.admin_create_email_otp_challenge(uuid,uuid,text)','EXECUTE') then
      raise exception 'P1 function review failed: OTP challenge creation EXECUTE grants are incorrect';
    end if;
  end if;

  if to_regprocedure('public.admin_increment_email_otp_attempt(uuid)') is not null then
    if has_function_privilege('anon','public.admin_increment_email_otp_attempt(uuid)','EXECUTE')
       or has_function_privilege('authenticated','public.admin_increment_email_otp_attempt(uuid)','EXECUTE')
       or not has_function_privilege('service_role','public.admin_increment_email_otp_attempt(uuid)','EXECUTE') then
      raise exception 'P1 function review failed: OTP attempt counter EXECUTE grants are incorrect';
    end if;
  end if;

  -- Intentional public endpoint: opt-in leaderboard only.
  if not has_function_privilege('anon','public.get_leaderboard()','EXECUTE')
     or not has_function_privilege('authenticated','public.get_leaderboard()','EXECUTE') then
    raise exception 'P1 function review failed: intentional opt-in leaderboard grants changed';
  end if;
end $$;

-- Deliberately no persistent change.
rollback;
