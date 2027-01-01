-- 20270101113010_harden_production_client_writes_and_definer_search_path
-- Follow-up candidate stacked on PR #8. Forward-only; validate on STAGING first.
-- Do not apply to Production without explicit Master approval.
-- Preserves existing RLS policies, RPC signatures, and approved public content reads.

-- Anonymous users may read only the existing public/free content. They cannot mutate
-- any of the seven application tables, even if an RLS policy is accidentally widened.
revoke insert, update, delete on table
  public.questions, public.learning_materials, public.profiles,
  public.exam_attempts, public.payment_orders, public.user_subscriptions,
  public.user_study_activity
from anon;

-- Table REVOKE does not clear independent column-level write grants.
do $anon_columns$
declare t text; c record;
begin
  foreach t in array array[
    'questions','learning_materials','profiles','exam_attempts',
    'payment_orders','user_subscriptions','user_study_activity'
  ] loop
    for c in select column_name from information_schema.columns
      where table_schema='public' and table_name=t
    loop
      execute format(
        'revoke insert (%1$I), update (%1$I) on table public.%2$I from anon',
        c.column_name, t
      );
    end loop;
  end loop;
end
$anon_columns$;

-- Candidate attempts, payment orders, subscriptions and study activity are written
-- only by their SECURITY DEFINER RPC/trigger paths, never directly by authenticated clients.
revoke insert, update, delete on table
  public.exam_attempts, public.payment_orders,
  public.user_subscriptions, public.user_study_activity
from authenticated;

do $auth_columns$
declare t text; c record;
begin
  foreach t in array array[
    'exam_attempts','payment_orders','user_subscriptions','user_study_activity'
  ] loop
    for c in select column_name from information_schema.columns
      where table_schema='public' and table_name=t
    loop
      execute format(
        'revoke insert (%1$I), update (%1$I) on table public.%2$I from authenticated',
        c.column_name, t
      );
    end loop;
  end loop;
end
$auth_columns$;

-- Pin every Production application SECURITY DEFINER function to an empty search_path.
-- Function bodies are schema-qualified; the same settings are already present in Staging.
alter function public.admin_list_students(text, integer, integer) set search_path = '';
alter function public.apply_payment_notification(text, text, jsonb) set search_path = '';
alter function public.get_admin_questions() set search_path = '';
alter function public.get_exam_review(uuid) set search_path = '';
alter function public.get_leaderboard() set search_path = '';
alter function public.handle_new_user() set search_path = '';
alter function public.record_exam_daily_activity() set search_path = '';
alter function public.submit_exam_attempt(text, text, jsonb, integer) set search_path = '';

-- Fail closed while preserving the intended participant/admin write paths.
do $assertions$
declare t text; c record;
begin
  foreach t in array array[
    'questions','learning_materials','profiles','exam_attempts',
    'payment_orders','user_subscriptions','user_study_activity'
  ] loop
    if has_table_privilege('anon',format('public.%I',t),'INSERT')
       or has_table_privilege('anon',format('public.%I',t),'UPDATE')
       or has_table_privilege('anon',format('public.%I',t),'DELETE') then
      raise exception 'Anon table write privilege remains on public.%',t;
    end if;
    for c in select column_name from information_schema.columns
      where table_schema='public' and table_name=t
    loop
      if has_column_privilege('anon',format('public.%I',t),c.column_name,'INSERT')
         or has_column_privilege('anon',format('public.%I',t),c.column_name,'UPDATE') then
        raise exception 'Anon column write privilege remains on public.%.%',t,c.column_name;
      end if;
    end loop;
  end loop;

  foreach t in array array[
    'exam_attempts','payment_orders','user_subscriptions','user_study_activity'
  ] loop
    if has_table_privilege('authenticated',format('public.%I',t),'INSERT')
       or has_table_privilege('authenticated',format('public.%I',t),'UPDATE')
       or has_table_privilege('authenticated',format('public.%I',t),'DELETE') then
      raise exception 'Authenticated direct table write remains on public.%',t;
    end if;
    for c in select column_name from information_schema.columns
      where table_schema='public' and table_name=t
    loop
      if has_column_privilege('authenticated',format('public.%I',t),c.column_name,'INSERT')
         or has_column_privilege('authenticated',format('public.%I',t),c.column_name,'UPDATE') then
        raise exception 'Authenticated direct column write remains on public.%.%',t,c.column_name;
      end if;
    end loop;
  end loop;

  if not has_table_privilege('authenticated','public.profiles','INSERT')
     or not has_table_privilege('authenticated','public.profiles','UPDATE')
     or not has_table_privilege('authenticated','public.questions','INSERT')
     or not has_table_privilege('authenticated','public.questions','UPDATE')
     or not has_table_privilege('authenticated','public.questions','DELETE')
     or not has_table_privilege('authenticated','public.learning_materials','INSERT')
     or not has_table_privilege('authenticated','public.learning_materials','UPDATE')
     or not has_table_privilege('authenticated','public.learning_materials','DELETE') then
    raise exception 'Required profile self-service or admin content CRUD grants were removed';
  end if;

  if not has_table_privilege('anon','public.learning_materials','SELECT')
     or not has_column_privilege('anon','public.questions','question','SELECT') then
    raise exception 'Approved public/free content read grants were removed';
  end if;

  if exists(
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.prosecdef
      and not coalesce(p.proconfig,array[]::text[]) @> array['search_path=""']::text[]
  ) then
    raise exception 'A public SECURITY DEFINER function does not have an empty search_path';
  end if;
end
$assertions$;
