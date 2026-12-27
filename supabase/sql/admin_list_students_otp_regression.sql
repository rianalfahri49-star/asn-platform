-- Static regression assertions for the admin student-directory OTP gate.
-- Run after the candidate migration in STAGING only.
do $test$
declare
  v_definition text;
  v_function regprocedure := 'public.admin_list_students(text,integer,integer)'::regprocedure;
begin
  select pg_get_functiondef(v_function) into v_definition;

  if position('private.is_admin_email_otp_verified()' in v_definition) = 0 then
    raise exception 'FAIL: admin_list_students does not enforce the verified OTP session';
  end if;

  if position('to_regclass' in v_definition) > 0 then
    raise exception 'FAIL: admin_list_students still has an optional OTP-table bypass';
  end if;

  if not has_function_privilege('authenticated', v_function, 'EXECUTE') then
    raise exception 'FAIL: authenticated role cannot execute the guarded RPC';
  end if;

  if has_function_privilege('anon', v_function, 'EXECUTE') then
    raise exception 'FAIL: anon role can execute the admin student-directory RPC';
  end if;

  raise notice 'PASS: admin_list_students has an unconditional OTP-session guard and expected EXECUTE grants';
end;
$test$;
