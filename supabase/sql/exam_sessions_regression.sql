-- Static regression checks for server-authoritative CAT sessions.
-- Run in STAGING after 20261227200000_server_authoritative_exam_sessions.sql.
do $test$
declare
  fn regprocedure;
  def text;
  cfg text[];
begin
  if to_regclass('public.exam_sessions') is null then raise exception 'FAIL: exam_sessions table missing'; end if;
  if not (select relrowsecurity from pg_class where oid='public.exam_sessions'::regclass) then raise exception 'FAIL: RLS is disabled'; end if;
  if to_regclass('public.exam_sessions_one_active_per_user_idx') is null then raise exception 'FAIL: one-active-session unique index missing'; end if;

  foreach fn in array array[
    'public.start_exam_session(uuid[])'::regprocedure,
    'public.save_exam_session(uuid,jsonb)'::regprocedure,
    'public.get_active_exam_session()'::regprocedure,
    'public.submit_exam_session(uuid)'::regprocedure
  ] loop
    select pg_get_functiondef(fn),p.proconfig into def,cfg from pg_proc p where p.oid=fn;
    if not (coalesce(cfg,array[]::text[]) @> array['search_path=""']::text[]) then
      raise exception 'FAIL: % must have empty search_path',fn;
    end if;
    if has_function_privilege('anon',fn,'EXECUTE') then raise exception 'FAIL: anon can execute %',fn; end if;
    if not has_function_privilege('authenticated',fn,'EXECUTE') then raise exception 'FAIL: authenticated cannot execute %',fn; end if;
  end loop;

  select pg_get_functiondef('public.start_exam_session(uuid[])'::regprocedure) into def;
  if position('pg_advisory_xact_lock' in lower(def))=0 or position('where user_id=v_user_id and status=''in_progress''' in lower(def))=0 then
    raise exception 'FAIL: start retry does not reuse the active session';
  end if;

  select pg_get_functiondef('public.submit_exam_session(uuid)'::regprocedure) into def;
  if position('for update' in lower(def))=0 or position('status=''submitted''' in lower(def))=0 then
    raise exception 'FAIL: submission is not serialized/idempotent';
  end if;
  if position('least(pg_catalog.clock_timestamp(),v_session.deadline_at)' in lower(def))=0 then
    raise exception 'FAIL: duration is not derived from server deadline';
  end if;

  select pg_get_functiondef('public.save_exam_session(uuid,jsonb)'::regprocedure) into def;
  if position('v_now>=v_session.deadline_at' in lower(def))=0 then
    raise exception 'FAIL: autosave does not enforce server deadline';
  end if;
  -- Participant isolation: every session/review RPC must bind reads and writes to auth.uid().
  select pg_get_functiondef('public.get_active_exam_session()'::regprocedure) into def;
  if position('s.user_id=v_user_id' in lower(def))=0 then
    raise exception 'FAIL: get_active_exam_session does not filter by caller ownership';
  end if;

  select pg_get_functiondef('public.save_exam_session(uuid,jsonb)'::regprocedure) into def;
  if position('whereid=p_session_idanduser_id=v_user_id' in regexp_replace(lower(def),'[[:space:]]+','','g'))=0 then
    raise exception 'FAIL: save_exam_session does not lock an owned session';
  end if;

  select pg_get_functiondef('public.submit_exam_session(uuid)'::regprocedure) into def;
  if position('whereid=p_session_idanduser_id=v_user_id' in regexp_replace(lower(def),'[[:space:]]+','','g'))=0 then
    raise exception 'FAIL: submit_exam_session does not lock an owned session';
  end if;

  select pg_get_functiondef('public.get_exam_review(uuid)'::regprocedure) into def;
  if position('ea.id=p_attempt_id' in regexp_replace(lower(def),'\s+','','g'))=0 or position('ea.user_id=v_user_id' in regexp_replace(lower(def),'\s+','','g'))=0 then
    raise exception 'FAIL: get_exam_review does not restrict review to attempt owner';
  end if;

  if not exists (
    select 1 from pg_policies
    where schemaname='public' and tablename='exam_sessions'
      and cmd='SELECT' and position('auth.uid()' in lower(coalesce(qual,'')))>0
      and position('user_id' in lower(coalesce(qual,'')))>0
  ) then
    raise exception 'FAIL: exam_sessions own-row SELECT policy missing';
  end if;

  if exists (
    select 1 from pg_policies
    where schemaname='public' and tablename='exam_sessions'
      and cmd in ('INSERT','UPDATE','DELETE','ALL')
      and ('authenticated'=any(roles) or 'public'=any(roles))
  ) then
    raise exception 'FAIL: direct client write policy exists on exam_sessions';
  end if;

  raise notice 'PASS: CAT session schema, RLS, grants, server deadline, autosave and serialized submit';
end
$test$;

-- Negative auth: anon must not execute the start RPC.
do $negative$
begin
  perform set_config('request.jwt.claims','{"role":"anon"}',true);
  begin
    perform * from public.start_exam_session(array[]::uuid[]);
    raise exception 'FAIL: unauthenticated start was accepted';
  exception when insufficient_privilege or sqlstate '28000' then
    raise notice 'PASS: anon cannot start CAT sessions';
  end;
end
$negative$;
