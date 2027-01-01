-- 20270101110800_harden_remaining_client_privileges
-- Forward-only candidate. Depends on PR #8's production privilege remediation candidate.
-- Validate on STAGING first. Never apply to Production without explicit Master approval.
-- This migration changes grants only; it does not change RLS policies or application contracts.

do $migration$
declare
  t text;
  c record;
begin
  foreach t in array array[
    'questions','learning_materials','profiles','exam_attempts',
    'payment_orders','user_subscriptions','user_study_activity'
  ] loop
    execute format(
      'revoke truncate, references, trigger on table public.%I from anon, authenticated',
      t
    );

    for c in
      select column_name
      from information_schema.columns
      where table_schema='public' and table_name=t
    loop
      execute format(
        'revoke references (%I) on table public.%I from anon, authenticated',
        c.column_name, t
      );
    end loop;
  end loop;
end
$migration$;

-- These tables have no anonymous-read use case. Authenticated self-service reads
-- remain protected by the existing RLS policies.
revoke select on table public.profiles, public.user_subscriptions from anon;
do $migration$
declare
  t text;
  c record;
begin
  foreach t in array array['profiles','user_subscriptions'] loop
    for c in
      select column_name
      from information_schema.columns
      where table_schema='public' and table_name=t
    loop
      execute format(
        'revoke select (%I) on table public.%I from anon',
        c.column_name, t
      );
    end loop;
  end loop;
end
$migration$;

-- Fail closed if forbidden client privileges survive or required reads are lost.
do $assertions$
declare
  t text;
  c record;
begin
  foreach t in array array[
    'questions','learning_materials','profiles','exam_attempts',
    'payment_orders','user_subscriptions','user_study_activity'
  ] loop
    if has_table_privilege('anon', format('public.%I',t), 'TRUNCATE')
       or has_table_privilege('authenticated', format('public.%I',t), 'TRUNCATE') then
      raise exception 'Client TRUNCATE remains on public.%', t;
    end if;
    if has_table_privilege('anon', format('public.%I',t), 'REFERENCES')
       or has_table_privilege('authenticated', format('public.%I',t), 'REFERENCES') then
      raise exception 'Client table REFERENCES remains on public.%', t;
    end if;
    if has_table_privilege('anon', format('public.%I',t), 'TRIGGER')
       or has_table_privilege('authenticated', format('public.%I',t), 'TRIGGER') then
      raise exception 'Client TRIGGER remains on public.%', t;
    end if;

    for c in
      select column_name
      from information_schema.columns
      where table_schema='public' and table_name=t
    loop
      if has_column_privilege('anon',format('public.%I',t),c.column_name,'REFERENCES')
         or has_column_privilege('authenticated',format('public.%I',t),c.column_name,'REFERENCES') then
        raise exception 'Client column REFERENCES remains on public.%.%', t, c.column_name;
      end if;
    end loop;
  end loop;

  if has_table_privilege('anon','public.profiles','SELECT')
     or has_table_privilege('anon','public.user_subscriptions','SELECT') then
    raise exception 'Anon table SELECT remains on private participant tables';
  end if;
  foreach t in array array['profiles','user_subscriptions'] loop
    for c in
      select column_name
      from information_schema.columns
      where table_schema='public' and table_name=t
    loop
      if has_column_privilege('anon',format('public.%I',t),c.column_name,'SELECT') then
        raise exception 'Anon column SELECT remains on public.%.%', t, c.column_name;
      end if;
    end loop;
  end loop;

  if not has_table_privilege('authenticated','public.profiles','SELECT')
     or not has_table_privilege('authenticated','public.profiles','INSERT')
     or not has_table_privilege('authenticated','public.profiles','UPDATE')
     or not has_table_privilege('authenticated','public.user_subscriptions','SELECT') then
    raise exception 'Required authenticated self-service grants were removed';
  end if;
  if not has_table_privilege('anon','public.learning_materials','SELECT') then
    raise exception 'Public free learning-material read was unexpectedly removed';
  end if;
  if not has_column_privilege('anon','public.questions','question','SELECT') then
    raise exception 'Public question-content read was unexpectedly removed';
  end if;
end
$assertions$;
