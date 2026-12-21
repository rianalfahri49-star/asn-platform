-- Atomic, expiry-safe OTP challenge consumption.
-- Apply only after review and STAGING regression tests. Never apply directly to Production.

create or replace function public.admin_consume_email_otp_challenge(
  p_challenge_id uuid,
  p_user_id uuid,
  p_session_id uuid,
  p_code_hash text,
  p_attempts integer
)
returns table (consumed_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_expires_at timestamptz;
  v_consumed_at timestamptz;
begin
  -- Lock first; the expiry comparison below uses wall-clock time after any lock wait.
  select c.expires_at
    into v_expires_at
  from public.admin_email_otp_challenges c
  where c.id = p_challenge_id
    and c.user_id = p_user_id
    and c.session_id = p_session_id
    and c.code_hash = p_code_hash
    and c.attempts = p_attempts
    and c.consumed_at is null
  for update;

  if not found then
    return;
  end if;

  if v_expires_at <= clock_timestamp() then
    update public.admin_email_otp_challenges c
      set consumed_at = clock_timestamp()
    where c.id = p_challenge_id
      and c.consumed_at is null;
    return;
  end if;

  update public.admin_email_otp_challenges c
    set consumed_at = clock_timestamp()
  where c.id = p_challenge_id
    and c.user_id = p_user_id
    and c.session_id = p_session_id
    and c.code_hash = p_code_hash
    and c.attempts = p_attempts
    and c.consumed_at is null
    and c.expires_at > clock_timestamp()
  returning c.consumed_at into v_consumed_at;

  if v_consumed_at is null then
    return;
  end if;

  return query select v_consumed_at;
end;
$function$;

revoke all on function public.admin_consume_email_otp_challenge(uuid, uuid, uuid, text, integer)
  from public, anon, authenticated;
grant execute on function public.admin_consume_email_otp_challenge(uuid, uuid, uuid, text, integer)
  to service_role;
