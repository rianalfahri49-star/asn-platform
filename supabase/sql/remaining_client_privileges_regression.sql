-- Read-only regression for 20270101111420_harden_remaining_client_privileges.
-- Run on STAGING after the candidate migration; this script performs no DDL/DML.
do $test$
declare
  t text;
  c record;
begin
  foreach t in array array[
    'questions','learning_materials','profiles','exam_attempts',
    'payment_orders','user_subscriptions','user_study_activity'
  ] loop
    if has_table_privilege('anon',format('public.%I',t),'TRUNCATE')
       or has_table_privilege('authenticated',format('public.%I',t),'TRUNCATE')
       or has_table_privilege('anon',format('public.%I',t),'REFERENCES')
       or has_table_privilege('authenticated',format('public.%I',t),'REFERENCES')
       or has_table_privilege('anon',format('public.%I',t),'TRIGGER')
       or has_table_privilege('authenticated',format('public.%I',t),'TRIGGER') then
      raise exception 'FAIL: client TRUNCATE/REFERENCES/TRIGGER remains on %',t;
    end if;
    for c in select column_name from information_schema.columns
      where table_schema='public' and table_name=t
    loop
      if has_column_privilege('anon',format('public.%I',t),c.column_name,'REFERENCES')
         or has_column_privilege('authenticated',format('public.%I',t),c.column_name,'REFERENCES') then
        raise exception 'FAIL: client column REFERENCES remains on %.%',t,c.column_name;
      end if;
    end loop;
  end loop;

  if has_table_privilege('anon','public.profiles','SELECT')
     or has_table_privilege('anon','public.user_subscriptions','SELECT') then
    raise exception 'FAIL: anon SELECT remains on private participant tables';
  end if;
  foreach t in array array['profiles','user_subscriptions'] loop
    for c in select column_name from information_schema.columns
      where table_schema='public' and table_name=t
    loop
      if has_column_privilege('anon',format('public.%I',t),c.column_name,'SELECT') then
        raise exception 'FAIL: anon SELECT remains on %.%',t,c.column_name;
      end if;
    end loop;
  end loop;

  if not has_table_privilege('authenticated','public.profiles','SELECT')
     or not has_table_privilege('authenticated','public.profiles','INSERT')
     or not has_table_privilege('authenticated','public.profiles','UPDATE')
     or not has_table_privilege('authenticated','public.user_subscriptions','SELECT') then
    raise exception 'FAIL: authenticated self-service read/write grants changed';
  end if;
  if not has_table_privilege('anon','public.learning_materials','SELECT')
     or not has_column_privilege('anon','public.questions','question','SELECT') then
    raise exception 'FAIL: public free-content read grants changed';
  end if;
  raise notice 'PASS: client table/column grants meet least-privilege regression';
end
$test$;
