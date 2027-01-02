-- Require the same server-verified email OTP session for the admin question bank RPC.
-- Apply to STAGING first after migration review; never apply directly to Production.
-- This SECURITY DEFINER RPC returns answer keys, so role-only authorization is insufficient.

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
set search_path = ''
as $function$
begin
  if coalesce((select auth.jwt() -> 'app_metadata' ->> 'role'), '') <> 'admin' then
    raise exception 'Admin access required' using errcode = '42501';
  end if;

  if not private.is_admin_email_otp_verified() then
    raise exception 'Verified admin session required' using errcode = '42501';
  end if;

  return query
  select q.id, q.category, q.topic, q.question, q.options, q.correct_answer,
         q.explanation, q.is_published, q.is_premium, q.created_at, q.updated_at
  from public.questions q
  order by q.created_at desc;
end;
$function$;

revoke all on function public.get_admin_questions() from public, anon;
grant execute on function public.get_admin_questions() to authenticated, service_role;
