-- Atomic, expiry-safe OTP operations.
-- Forward-only candidate: apply to STAGING only after review and regression tests.
-- Do not apply directly to Production.

-- OTP issuance: take the per-user advisory lock before reading the wall clock.
-- This prevents lock contention from consuming the five-minute validity window.
create or replace function public.admin_create_email_otp_challenge(
  p_user_id uuid,
  p_session_id uuid,
  p_code_hash text
)
returns table (challenge_id uuid, expires_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_now timestamptz;
  v_recent_count integer;
  v_latest_created timestamptz;
  v_challenge_id uuid;
  v_expires_at timestamptz;
begin
  perform pg_advisory_xact_lock(hashtextextended(p_user_id::text, 0));
  v_now := clock_timestamp();
  v_expires_at := v_now + interval '5 minutes';

  select count(*) into v_recent_count
  from public.admin_email_otp_challenges c
  where c.user_id = p_user_id
    and c.created_at >= v_now - interval '15 minutes';

  if v_recent_count >= 5 then
    raise exception 'OTP_RATE_LIMIT';
  end if;

  select c.created_at into v_latest_created
  from public.admin_email_otp_challenges c
  where c.user_id = p_user_id
  order by c.created_at desc
  limit 1;

  if v_latest_created is not null and v_now - v_latest_created < interval '60 seconds' then
    raise exception 'OTP_COOLDOWN';
  end if;

  update public.admin_email_otp_challenges
  set consumed_at = v_now
  where user_id = p_user_id and consumed_at is null;

  insert into public.admin_email_otp_challenges(user_id, session_id, code_hash, expires_at)
  values (p_user_id, p_session_id, p_code_hash, v_expires_at)
  returning id into v_challenge_id;

  return query select v_challenge_id, v_expires_at;
end;
$function$;

-- Invalid-attempt counter: lock first, then compare against wall-clock expiry.
create or replace function public.admin_increment_email_otp_attempt(p_challenge_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_expires_at timestamptz;
  v_attempts integer;
begin
  select c.expires_at, c.attempts
    into v_expires_at, v_attempts
  from public.admin_email_otp_challenges c
  where c.id = p_challenge_id
    and c.consumed_at is null
    and c.attempts < 5
  for update;

  if not found or v_expires_at <= clock_timestamp() then
    return null;
  end if;

  update public.admin_email_otp_challenges c
    set attempts = c.attempts + 1
  where c.id = p_challenge_id
    and c.consumed_at is null
    and c.attempts = v_attempts
    and c.attempts < 5
    and c.expires_at > clock_timestamp()
  returning c.attempts into v_attempts;

  return v_attempts;
end;
$function$;

-- Consume only after acquiring the row lock and checking expiry with clock_timestamp().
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

revoke all on function public.admin_create_email_otp_challenge(uuid, uuid, text)
  from public, anon, authenticated;
revoke all on function public.admin_increment_email_otp_attempt(uuid)
  from public, anon, authenticated;
revoke all on function public.admin_consume_email_otp_challenge(uuid, uuid, uuid, text, integer)
  from public, anon, authenticated;

grant execute on function public.admin_create_email_otp_challenge(uuid, uuid, text) to service_role;
grant execute on function public.admin_increment_email_otp_attempt(uuid) to service_role;
grant execute on function public.admin_consume_email_otp_challenge(uuid, uuid, uuid, text, integer)
  to service_role;
