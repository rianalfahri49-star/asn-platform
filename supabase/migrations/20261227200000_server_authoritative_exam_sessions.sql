-- Server-authoritative CAT sessions with durable autosave and exactly-once finalization.
-- Candidate for Website User PR #7. Apply to STAGING only after review.
create table if not exists public.exam_sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  question_ids uuid[] not null,
  answers jsonb not null default '[]'::jsonb,
  started_at timestamptz not null default pg_catalog.clock_timestamp(),
  deadline_at timestamptz not null,
  status text not null default 'in_progress' check (status in ('in_progress','submitted')),
  attempt_id uuid unique references public.exam_attempts(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint exam_sessions_question_count check (pg_catalog.cardinality(question_ids) between 1 and 110),
  constraint exam_sessions_deadline check (deadline_at > started_at)
);
create index if not exists exam_sessions_user_active_idx
  on public.exam_sessions(user_id, deadline_at desc) where status='in_progress';
alter table public.exam_sessions enable row level security;
revoke all on public.exam_sessions from anon, authenticated;
grant select on public.exam_sessions to authenticated;
drop policy if exists "Users can read own exam sessions" on public.exam_sessions;
create policy "Users can read own exam sessions" on public.exam_sessions
  for select to authenticated using (auth.uid()=user_id);

create or replace function public.start_exam_session(p_question_ids uuid[])
returns table(session_id uuid, started_at timestamptz, deadline_at timestamptz, question_ids uuid[])
language plpgsql security definer set search_path=''
as $function$
declare v_user_id uuid:=auth.uid(); v_count integer; v_now timestamptz:=pg_catalog.clock_timestamp(); v_session_id uuid; v_deadline timestamptz;
begin
  if v_user_id is null then raise exception 'Authentication required' using errcode='28000'; end if;
  if p_question_ids is null or pg_catalog.cardinality(p_question_ids)<1 or pg_catalog.cardinality(p_question_ids)>110 then
    raise exception 'Invalid question list' using errcode='22023';
  end if;
  if pg_catalog.cardinality(p_question_ids)<>(select count(distinct qid) from pg_catalog.unnest(p_question_ids) as q(qid)) then
    raise exception 'Duplicate question IDs' using errcode='22023';
  end if;
  select count(*) into v_count from public.questions q
   where q.id=any(p_question_ids) and q.is_published and not q.is_premium;
  if v_count<>pg_catalog.cardinality(p_question_ids) then
    raise exception 'One or more questions are unavailable' using errcode='22023';
  end if;
  v_deadline:=v_now+pg_catalog.make_interval(secs=>least(6600,pg_catalog.cardinality(p_question_ids)*60));
  insert into public.exam_sessions(user_id,question_ids,started_at,deadline_at)
  values(v_user_id,p_question_ids,v_now,v_deadline) returning id into v_session_id;
  return query select v_session_id,v_now,v_deadline,p_question_ids;
end;
$function$;

create or replace function public.save_exam_session(p_session_id uuid,p_answers jsonb)
returns table(saved_at timestamptz,deadline_at timestamptz)
language plpgsql security definer set search_path=''
as $function$
declare v_user_id uuid:=auth.uid(); v_session public.exam_sessions%rowtype; v_now timestamptz:=pg_catalog.clock_timestamp();
begin
  if v_user_id is null then raise exception 'Authentication required' using errcode='28000'; end if;
  select * into v_session from public.exam_sessions where id=p_session_id and user_id=v_user_id for update;
  if not found then raise exception 'Exam session not found' using errcode='P0002'; end if;
  if v_session.status<>'in_progress' then raise exception 'Exam session already submitted' using errcode='55000'; end if;
  if v_now>=v_session.deadline_at then raise exception 'Exam session deadline passed' using errcode='57014'; end if;
  if p_answers is null or pg_catalog.jsonb_typeof(p_answers) is distinct from 'array'
     or pg_catalog.jsonb_array_length(p_answers)<>pg_catalog.cardinality(v_session.question_ids) then
    raise exception 'Invalid answer snapshot' using errcode='22023';
  end if;
  if exists (
    select 1 from pg_catalog.jsonb_array_elements(p_answers) item(value)
    where pg_catalog.jsonb_typeof(item.value)<>'object'
       or pg_catalog.jsonb_typeof(item.value->'question_id')<>'string'
       or pg_catalog.jsonb_typeof(item.value->'is_marked') is distinct from 'boolean'
       or (item.value ? 'answer') is not true
       or (pg_catalog.jsonb_typeof(item.value->'answer') is distinct from 'string' and pg_catalog.jsonb_typeof(item.value->'answer') is distinct from 'null')
       or ((item.value->>'answer') is not null and (item.value->>'answer') not in ('A','B','C','D','E'))
  ) then raise exception 'Invalid answer format' using errcode='22023'; end if;
  if exists (
    select 1 from pg_catalog.jsonb_to_recordset(p_answers) a(question_id uuid,answer text,is_marked boolean)
    where a.question_id is null or not (a.question_id=any(v_session.question_ids))
  ) then raise exception 'Answer references a question outside this session' using errcode='22023'; end if;
  if (select count(distinct a.question_id) from pg_catalog.jsonb_to_recordset(p_answers) a(question_id uuid,answer text,is_marked boolean))<>pg_catalog.cardinality(v_session.question_ids) then
    raise exception 'Answer snapshot must include every session question exactly once' using errcode='22023';
  end if;
  update public.exam_sessions set answers=p_answers,updated_at=v_now where id=p_session_id;
  return query select v_now,v_session.deadline_at;
end;
$function$;

create or replace function public.get_active_exam_session()
returns table(session_id uuid,question_ids uuid[],answers jsonb,started_at timestamptz,deadline_at timestamptz,status text,attempt_id uuid)
language plpgsql stable security definer set search_path=''
as $function$
declare v_user_id uuid:=auth.uid();
begin
  if v_user_id is null then raise exception 'Authentication required' using errcode='28000'; end if;
  return query select s.id,s.question_ids,s.answers,s.started_at,s.deadline_at,s.status,s.attempt_id
    from public.exam_sessions s where s.user_id=v_user_id and s.status='in_progress'
    order by s.started_at desc limit 1;
end;
$function$;

create or replace function public.submit_exam_session(p_session_id uuid)
returns table(attempt_id uuid,total_questions integer,correct_answers integer,score integer,completed_at timestamptz)
language plpgsql security definer set search_path=''
as $function$
declare
  v_user_id uuid:=auth.uid();
  v_session public.exam_sessions%rowtype;
  v_answers jsonb;
  v_duration integer;
  v_attempt_id uuid;
  v_total integer;
  v_correct integer;
  v_score integer;
  v_completed timestamptz;
begin
  if v_user_id is null then raise exception 'Authentication required' using errcode='28000'; end if;
  select * into v_session from public.exam_sessions where id=p_session_id and user_id=v_user_id for update;
  if not found then raise exception 'Exam session not found' using errcode='P0002'; end if;
  if v_session.status='submitted' and v_session.attempt_id is not null then
    return query select ea.id,ea.total_questions,ea.correct_answers,ea.score,ea.completed_at
      from public.exam_attempts ea where ea.id=v_session.attempt_id;
    return;
  end if;
  v_answers:=v_session.answers;
  if v_answers='[]'::jsonb then
    select pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('question_id',x.question_id,'answer',null,'is_marked',false) order by x.ordinality)
    into v_answers from pg_catalog.unnest(v_session.question_ids) with ordinality x(question_id,ordinality);
  end if;
  v_duration:=least(6600,greatest(0,pg_catalog.floor(extract(epoch from (least(pg_catalog.clock_timestamp(),v_session.deadline_at)-v_session.started_at)))::integer));
  select s.attempt_id,s.total_questions,s.correct_answers,s.score
    into v_attempt_id,v_total,v_correct,v_score
    from public.submit_exam_attempt('Simulasi CAT SKD','SKD',v_answers,v_duration) s;
  select ea.completed_at into v_completed from public.exam_attempts ea where ea.id=v_attempt_id;
  update public.exam_sessions set status='submitted',attempt_id=v_attempt_id,updated_at=pg_catalog.clock_timestamp()
    where id=p_session_id;
  return query select v_attempt_id,v_total,v_correct,v_score,v_completed;
end;
$function$;

revoke all on function public.start_exam_session(uuid[]) from public,anon;
revoke all on function public.save_exam_session(uuid,jsonb) from public,anon;
revoke all on function public.get_active_exam_session() from public,anon;
revoke all on function public.submit_exam_session(uuid) from public,anon;
grant execute on function public.start_exam_session(uuid[]) to authenticated;
grant execute on function public.save_exam_session(uuid,jsonb) to authenticated;
grant execute on function public.get_active_exam_session() to authenticated;
grant execute on function public.submit_exam_session(uuid) to authenticated;
