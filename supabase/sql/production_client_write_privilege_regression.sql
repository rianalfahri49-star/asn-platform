-- Read-only regression for 20270101113000_harden_production_client_writes_and_definer_search_path.
-- Run after candidate migration. This script performs no DDL/DML.
do $test$
declare t text; c record;
begin
  foreach t in array array[
    'questions','learning_materials','profiles','exam_attempts',
    'payment_orders','user_subscriptions','user_study_activity'
  ] loop
    if has_table_privilege('anon',format('public.%I',t),'INSERT')
       or has_table_privilege('anon',format('public.%I',t),'UPDATE')
       or has_table_privilege('anon',format('public.%I',t),'DELETE') then
      raise exception 'FAIL: anon table writes remain on %',t;
    end if;
    for c in select column_name from information_schema.columns
      where table_schema='public' and table_name=t
    loop
      if has_column_privilege('anon',format('public.%I',t),c.column_name,'INSERT')
         or has_column_privilege('anon',format('public.%I',t),c.column_name,'UPDATE') then
        raise exception 'FAIL: anon column writes remain on %.%',t,c.column_name;
      end if;
    end loop;
  end loop;

  foreach t in array array[
    'exam_attempts','payment_orders','user_subscriptions','user_study_activity'
  ] loop
    if has_table_privilege('authenticated',format('public.%I',t),'INSERT')
       or has_table_privilege('authenticated',format('public.%I',t),'UPDATE')
       or has_table_privilege('authenticated',format('public.%I',t),'DELETE') then
      raise exception 'FAIL: authenticated direct writes remain on %',t;
    end if;
    for c in select column_name from information_schema.columns
      where table_schema='public' and table_name=t
    loop
      if has_column_privilege('authenticated',format('public.%I',t),c.column_name,'INSERT')
         or has_column_privilege('authenticated',format('public.%I',t),c.column_name,'UPDATE') then
        raise exception 'FAIL: authenticated column writes remain on %.%',t,c.column_name;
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
    raise exception 'FAIL: profile self-service or admin CRUD grants missing';
  end if;

  if not has_table_privilege('anon','public.learning_materials','SELECT')
     or not has_column_privilege('anon','public.questions','question','SELECT') then
    raise exception 'FAIL: approved public/free content reads missing';
  end if;

  if exists(
    select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.prosecdef
      and not coalesce(p.proconfig,array[]::text[]) @> array['search_path=""']::text[]
  ) then
    raise exception 'FAIL: public SECURITY DEFINER function search_path is not empty';
  end if;
  raise notice 'PASS: client writes and SECURITY DEFINER search_path meet least privilege';
end
$test$;
