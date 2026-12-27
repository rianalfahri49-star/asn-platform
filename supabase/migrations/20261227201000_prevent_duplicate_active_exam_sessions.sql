-- Prevent duplicate active sessions per participant and return an existing session on retry.
create unique index if not exists exam_sessions_one_active_per_user_idx
  on public.exam_sessions(user_id) where status='in_progress';

create or replace function public.start_exam_session(p_question_ids uuid[])
returns table(session_id uuid, started_at timestamptz, deadline_at timestamptz, question_ids uuid[])
language plpgsql security definer set search_path=''
as $function$
declare
  v_user_id uuid:=auth.uid();
  v_count integer;
  v_now timestamptz:=pg_catalog.clock_timestamp();
  v_session public.exam_sessions%rowtype;
  v_deadline timestamptz;
begin
  if v_user_id is null then raise exception 'Authentication required' using errcode='28000'; end if;

  -- A retry after a lost response must return the already-created active session.
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(v_user_id::text,0));
  select * into v_session from public.exam_sessions
    where user_id=v_user_id and status='in_progress'
    order by started_at desc limit 1 for update;
  if found then
    return query select v_session.id,v_session.started_at,v_session.deadline_at,v_session.question_ids;
    return;
  end if;

  if p_question_ids is null or pg_catalog.cardinality(p_question_ids)<1 or pg_catalog.cardinality(p_question_ids)>110 then
    raise exception 'Invalid question list' using errcode='22023';
  end if;
  if pg_catalog.cardinality(p_question_ids)<>(select count(distinct q.qid) from pg_catalog.unnest(p_question_ids) as q(qid)) then
    raise exception 'Duplicate question IDs' using errcode='22023';
  end if;
  select count(*) into v_count from public.questions q
    where q.id=any(p_question_ids) and q.is_published and not q.is_premium;
  if v_count<>pg_catalog.cardinality(p_question_ids) then
    raise exception 'One or more questions are unavailable' using errcode='22023';
  end if;

  v_deadline:=v_now+pg_catalog.make_interval(secs=>least(6600,pg_catalog.cardinality(p_question_ids)*60));
  insert into public.exam_sessions(user_id,question_ids,started_at,deadline_at)
    values(v_user_id,p_question_ids,v_now,v_deadline)
    returning * into v_session;
  return query select v_session.id,v_session.started_at,v_session.deadline_at,v_session.question_ids;
end;
$function$;
