create or replace function public.get_admin_questions()
returns table (
  id uuid,
  category text,
  topic text,
  question text,
  options jsonb,
  correct_answer text,
  explanation text,
  is_published boolean,
  is_premium boolean,
  created_at timestamptz,
  updated_at timestamptz
)
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
begin
  if coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') <> 'admin' then
    raise exception 'Admin access required';
  end if;

  return query
  select q.id, q.category, q.topic, q.question, q.options, q.correct_answer,
         q.explanation, q.is_published, q.is_premium, q.created_at, q.updated_at
  from public.questions q
  order by q.created_at desc;
end;
$$;

revoke all on function public.get_admin_questions() from public;
revoke all on function public.get_admin_questions() from anon;
grant execute on function public.get_admin_questions() to authenticated;

revoke select (correct_answer) on public.questions from anon;
revoke select (correct_answer) on public.questions from authenticated;
