-- Run in STAGING after the get_admin_questions OTP migration.
do $test$
declare
  v_definition text;
  v_function regprocedure := 'public.get_admin_questions()'::regprocedure;
  v_rejected boolean := false;
begin
  select pg_get_functiondef(v_function) into v_definition;

  if position('private.is_admin_email_otp_verified()' in v_definition) = 0 then
    raise exception 'FAIL: get_admin_questions missing unconditional OTP guard';
  end if;
  if position('to_regclass' in v_definition) > 0 then
    raise exception 'FAIL: get_admin_questions contains optional OTP bypass';
  end if;
  if not has_function_privilege('authenticated', v_function, 'EXECUTE') then
    raise exception 'FAIL: authenticated cannot execute guarded RPC';
  end if;
  if has_function_privilege('anon', v_function, 'EXECUTE') then
    raise exception 'FAIL: anon can execute admin question RPC';
  end if;

  perform set_config('request.jwt.claims', '{"role":"authenticated","app_metadata":{"role":"admin"}}', true);
  begin
    perform * from public.get_admin_questions();
  exception when insufficient_privilege then
    v_rejected := true;
  end;
  if not v_rejected then
    raise exception 'FAIL: admin claim without verified OTP session was accepted';
  end if;

  raise notice 'PASS: get_admin_questions enforces OTP and rejects admin without verified session';
end;
$test$;
