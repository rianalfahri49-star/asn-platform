-- Align CAT scoring across environments and harden the SECURITY DEFINER RPC.
-- TKP uses per-option weights; TWK/TIU use 5 points for a correct answer.
-- This is a candidate migration in the Website User PR. Apply to staging only
-- after review and regression; production remains untouched.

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
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_total integer;
  v_correct integer;
  v_score integer;
  v_attempt_id uuid;
  v_answers jsonb;
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;

  if p_title is null or pg_catalog.length(pg_catalog.btrim(p_title)) = 0
     or pg_catalog.length(p_title) > 120 then
    raise exception 'Invalid exam title' using errcode = '22023';
  end if;

  if p_category is null or pg_catalog.length(pg_catalog.btrim(p_category)) = 0
     or pg_catalog.length(pg_catalog.btrim(p_category)) > 40 then
    raise exception 'Invalid exam category' using errcode = '22023';
  end if;

  if p_answers is null
     or pg_catalog.jsonb_typeof(p_answers) is distinct from 'array'
     or pg_catalog.jsonb_array_length(p_answers) < 1
     or pg_catalog.jsonb_array_length(p_answers) > 110 then
    raise exception 'Invalid answer list' using errcode = '22023';
  end if;

  if p_duration_seconds is null or p_duration_seconds < 0 or p_duration_seconds > 6600 then
    raise exception 'Invalid exam duration' using errcode = '22023';
  end if;

  if exists (
    select 1
    from pg_catalog.jsonb_array_elements(p_answers) as item(value)
    where pg_catalog.jsonb_typeof(item.value) is distinct from 'object'
       or pg_catalog.jsonb_typeof(item.value -> 'question_id') is distinct from 'string'
       or (item.value ? 'answer') is not true
       or (
         pg_catalog.jsonb_typeof(item.value -> 'answer') is distinct from 'null'
         and pg_catalog.jsonb_typeof(item.value -> 'answer') is distinct from 'string'
       )
       or ((item.value ->> 'answer') is not null and (item.value ->> 'answer') not in ('A','B','C','D','E'))
       or pg_catalog.jsonb_typeof(item.value -> 'is_marked') is distinct from 'boolean'
  ) then
    raise exception 'Invalid answer format' using errcode = '22023';
  end if;

  if exists (
    select 1
    from pg_catalog.jsonb_to_recordset(p_answers) as a(question_id uuid, answer text, is_marked boolean)
    where a.question_id is null
  ) then
    raise exception 'Invalid question ID' using errcode = '22023';
  end if;

  if (
    select pg_catalog.count(*) <> pg_catalog.count(distinct a.question_id)
    from pg_catalog.jsonb_to_recordset(p_answers) as a(question_id uuid, answer text, is_marked boolean)
  ) then
    raise exception 'Duplicate question IDs' using errcode = '22023';
  end if;

  select
    pg_catalog.count(*)::integer,
    pg_catalog.count(*) filter (where a.answer = q.correct_answer)::integer,
    COALESCE(
      pg_catalog.sum(
        case
          when a.answer is null then 0
          when q.category = 'TKP' then COALESCE((q.option_scores ->> a.answer)::integer, 1)
          else case when a.answer = q.correct_answer then 5 else 0 end
        end
      ),
      0
    )::integer
  into v_total, v_correct, v_score
  from pg_catalog.jsonb_to_recordset(p_answers) as a(question_id uuid, answer text, is_marked boolean)
  join public.questions q
    on q.id = a.question_id
   and q.is_published = true
   and q.is_premium = false;

  if v_total <> pg_catalog.jsonb_array_length(p_answers) then
    raise exception 'One or more questions are unavailable' using errcode = '22023';
  end if;

  if v_correct < 0 or v_correct > v_total or v_score < 0 or v_score > 550 then
    raise exception 'Calculated result is out of range' using errcode = '22023';
  end if;

  select COALESCE(
    pg_catalog.jsonb_object_agg(a.question_id::text, a.answer),
    '{}'::jsonb
  )
  into v_answers
  from pg_catalog.jsonb_to_recordset(p_answers) as a(question_id uuid, answer text, is_marked boolean);

  insert into public.exam_attempts (
    user_id, title, category, total_questions, correct_answers, score,
    duration_seconds, answers
  )
  values (
    v_user_id, pg_catalog.btrim(p_title), pg_catalog.btrim(p_category),
    v_total, v_correct, v_score, p_duration_seconds, v_answers
  )
  returning id into v_attempt_id;

  return query select v_attempt_id, v_total, v_correct, v_score;
end;
$function$;

revoke all on function public.submit_exam_attempt(text, text, jsonb, integer) from public, anon;
grant execute on function public.submit_exam_attempt(text, text, jsonb, integer) to authenticated;
