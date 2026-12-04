-- 20261204120000_staging_effective_privilege_cleanup
-- Forward-only staging hardening. Does not alter RLS policies or production.
do $$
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
    -- REFERENCES can also be granted independently at column level.
    for c in
      select column_name
      from information_schema.columns
      where table_schema = 'public' and table_name = t
    loop
      execute format(
        'revoke references (%I) on table public.%I from anon, authenticated',
        c.column_name, t
      );
    end loop;
  end loop;
end
$$;

-- Profiles are self-managed through INSERT/UPDATE under RLS; deletion is never a client operation.
revoke delete on table public.profiles from anon, authenticated;

-- Remove all anon SELECT avenues for attempts, including independent column grants.
revoke select on table public.exam_attempts from anon;
do $$
declare
  c record;
begin
  for c in
    select column_name
    from information_schema.columns
    where table_schema = 'public' and table_name = 'exam_attempts'
  loop
    execute format(
      'revoke select (%I) on table public.exam_attempts from anon',
      c.column_name
    );
  end loop;
end
$$;

-- Effective-privilege assertions: fail migration if any forbidden grant survives.
do $$
declare
  t text;
  c record;
begin
  foreach t in array array[
    'questions','learning_materials','profiles','exam_attempts',
    'payment_orders','user_subscriptions','user_study_activity'
  ] loop
    if has_table_privilege('anon', format('public.%I', t), 'TRUNCATE')
       or has_table_privilege('authenticated', format('public.%I', t), 'TRUNCATE') then
      raise exception 'Client TRUNCATE privilege remains on public.%', t;
    end if;
    if has_table_privilege('anon', format('public.%I', t), 'REFERENCES')
       or has_table_privilege('authenticated', format('public.%I', t), 'REFERENCES') then
      raise exception 'Client table REFERENCES privilege remains on public.%', t;
    end if;
    if has_table_privilege('anon', format('public.%I', t), 'TRIGGER')
       or has_table_privilege('authenticated', format('public.%I', t), 'TRIGGER') then
      raise exception 'Client TRIGGER privilege remains on public.%', t;
    end if;
    for c in
      select column_name
      from information_schema.columns
      where table_schema = 'public' and table_name = t
    loop
      if has_column_privilege('anon', format('public.%I', t), c.column_name, 'REFERENCES')
         or has_column_privilege('authenticated', format('public.%I', t), c.column_name, 'REFERENCES') then
        raise exception 'Client column REFERENCES remains on public.%.%', t, c.column_name;
      end if;
    end loop;
  end loop;

  if has_table_privilege('authenticated', 'public.questions', 'TRUNCATE')
     or has_table_privilege('authenticated', 'public.learning_materials', 'TRUNCATE')
     or has_table_privilege('authenticated', 'public.profiles', 'TRUNCATE') then
    raise exception 'Authenticated TRUNCATE remains on critical application tables';
  end if;

  if has_table_privilege('anon', 'public.exam_attempts', 'SELECT') then
    raise exception 'Anon table-level SELECT remains on exam_attempts';
  end if;
  for c in
    select column_name
    from information_schema.columns
    where table_schema = 'public' and table_name = 'exam_attempts'
  loop
    if has_column_privilege('anon', 'public.exam_attempts', c.column_name, 'SELECT') then
      raise exception 'Anon column SELECT remains on exam_attempts.%', c.column_name;
    end if;
  end loop;

  if has_table_privilege('anon', 'public.profiles', 'DELETE')
     or has_table_privilege('authenticated', 'public.profiles', 'DELETE') then
    raise exception 'Client DELETE remains on profiles';
  end if;

  -- Required participant self-service profile grants must remain available;
  -- row ownership is still enforced by the existing RLS policies.
  if not has_table_privilege('authenticated', 'public.profiles', 'INSERT')
     or not has_table_privilege('authenticated', 'public.profiles', 'UPDATE') then
    raise exception 'Authenticated own-profile INSERT/UPDATE grants were unexpectedly removed';
  end if;
end
$$;
