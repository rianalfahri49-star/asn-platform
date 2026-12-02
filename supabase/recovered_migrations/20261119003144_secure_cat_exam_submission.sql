drop policy if exists "Users can create own exam attempts" on public.exam_attempts;

create or replace function public.submit_exam_attempt(
  p_title text,
  p_category text,
  p_answers jsonb,
  p_duration_seconds integer
)
returns table (
  attempt_id uuid,
  total_questions integer,
  correct_answers integer,
  score integer
)
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_user_id uuid := auth.uid();
  v_total integer;
  v_correct integer;
  v_score integer;
  v_attempt_id uuid;
  v_answers jsonb;
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;

  if p_title is null or length(trim(p_title)) = 0 or length(p_title) > 120 then
    raise exception 'Invalid exam title';
  end if;

  if p_category is null or length(p_category) > 40 then
    raise exception 'Invalid exam category';
  end if;

  if jsonb_typeof(p_answers) <> 'array'
     or jsonb_array_length(p_answers) < 1
     or jsonb_array_length(p_answers) > 110 then
    raise exception 'Invalid answer list';
  end if;

  if p_duration_seconds is null or p_duration_seconds < 0 or p_duration_seconds > 6600 then
    raise exception 'Invalid exam duration';
  end if;

  if exists (
    select 1
    from jsonb_to_recordset(p_answers) as a(question_id uuid, answer text, is_marked boolean)
    where a.question_id is null
       or (a.answer is not null and a.answer not in ('A','B','C','D','E'))
  ) then
    raise exception 'Invalid answer format';
  end if;

  if (
    select count(*) <> count(distinct a.question_id)
    from jsonb_to_recordset(p_answers) as a(question_id uuid, answer text, is_marked boolean)
  ) then
    raise exception 'Duplicate question IDs';
  end if;

  select count(*)::integer,
         count(*) filter (where a.answer = q.correct_answer)::integer,
         coalesce(sum(case when a.answer = q.correct_answer then 5 else 0 end), 0)::integer
    into v_total, v_correct, v_score
  from jsonb_to_recordset(p_answers) as a(question_id uuid, answer text, is_marked boolean)
  join public.questions q
    on q.id = a.question_id
   and q.is_published = true
   and q.is_premium = false;

  if v_total <> jsonb_array_length(p_answers) then
    raise exception 'One or more questions are unavailable';
  end if;

  select coalesce(jsonb_object_agg(a.question_id::text, a.answer), '{}'::jsonb)
    into v_answers
  from jsonb_to_recordset(p_answers) as a(question_id uuid, answer text, is_marked boolean);

  insert into public.exam_attempts (
    user_id, title, category, total_questions, correct_answers, score,
    duration_seconds, answers
  ) values (
    v_user_id, trim(p_title), p_category, v_total, v_correct, v_score,
    p_duration_seconds, v_answers
  )
  returning id into v_attempt_id;

  return query select v_attempt_id, v_total, v_correct, v_score;
end;
$$;

revoke all on function public.submit_exam_attempt(text, text, jsonb, integer) from public;
revoke all on function public.submit_exam_attempt(text, text, jsonb, integer) from anon;
grant execute on function public.submit_exam_attempt(text, text, jsonb, integer) to authenticated;
