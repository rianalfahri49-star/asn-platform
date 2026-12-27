-- Enforce the verified OTP session for the admin student directory RPC.
-- This candidate is based on the already-verified STAGING function definition.
-- Apply to STAGING first; do not apply directly to Production.
--
-- SECURITY DEFINER bypasses table RLS. The role check alone is not sufficient:
-- require the session_id claim to match a live server-side OTP verification row.

create or replace function public.admin_list_students(
  p_search text default '',
  p_limit integer default 30,
  p_offset integer default 0
)
returns table (
  id uuid,
  email text,
  full_name text,
  created_at timestamptz,
  last_sign_in_at timestamptz,
  banned_until timestamptz,
  total_attempts bigint,
  latest_attempt_at timestamptz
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
  select
    u.id,
    u.email::text,
    coalesce(p.full_name, u.raw_user_meta_data ->> 'full_name', '')::text,
    u.created_at,
    u.last_sign_in_at,
    u.banned_until,
    count(ea.id)::bigint,
    max(ea.completed_at)
  from auth.users u
  left join public.profiles p on p.id = u.id
  left join public.exam_attempts ea on ea.user_id = u.id
  where coalesce(u.raw_app_meta_data ->> 'role', '') <> 'admin'
    and (
      coalesce(p_search, '') = ''
      or coalesce(p.full_name, u.raw_user_meta_data ->> 'full_name', '') ilike '%' || p_search || '%'
      or coalesce(u.email, '') ilike '%' || p_search || '%'
    )
  group by u.id, u.email, p.full_name, u.raw_user_meta_data, u.created_at,
           u.last_sign_in_at, u.banned_until
  order by u.created_at desc
  limit greatest(1, least(coalesce(p_limit, 30), 100))
  offset greatest(0, coalesce(p_offset, 0));
end;
$function$;

-- Keep the RPC available to signed-in clients; authorization is enforced inside
-- the SECURITY DEFINER function and is not delegated to caller-controlled metadata.
revoke all on function public.admin_list_students(text, integer, integer) from public, anon;
grant execute on function public.admin_list_students(text, integer, integer) to authenticated, service_role;
