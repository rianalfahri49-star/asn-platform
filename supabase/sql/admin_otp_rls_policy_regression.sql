-- Read-only regression for 20270101114500_enforce_admin_otp_rls_policies.
-- Run after candidate migration on Staging. No DDL/DML.
do $test$
declare v_policy record;
begin
  if to_regprocedure('private.is_admin_email_otp_verified()') is null then
    raise exception 'FAIL: OTP verification helper missing';
  end if;
  if not has_function_privilege('authenticated','private.is_admin_email_otp_verified()','EXECUTE')
     or has_function_privilege('anon','private.is_admin_email_otp_verified()','EXECUTE') then
    raise exception 'FAIL: OTP helper EXECUTE grants incorrect';
  end if;

  for v_policy in
    select * from (values
      ('exam_attempts','Admins can read all exam attempts','SELECT'),
      ('profiles','Admins can read all profiles','SELECT'),
      ('payment_orders','Admins can read payment orders','SELECT'),
      ('user_subscriptions','Admins can read subscriptions','SELECT'),
      ('questions','Admins can manage questions','ALL'),
      ('learning_materials','Admins manage materials','ALL')
    ) as expected(tablename,policyname,cmd)
  loop
    if not exists (
      select 1 from pg_policies p
      where p.schemaname='public'
        and p.tablename=v_policy.tablename
        and p.policyname=v_policy.policyname
        and p.cmd=v_policy.cmd
        and 'authenticated'=any(p.roles)
        and position('private.is_admin_email_otp_verified()' in lower(coalesce(p.qual,'')))>0
        and (
          v_policy.cmd='SELECT'
          or position('private.is_admin_email_otp_verified()' in lower(coalesce(p.with_check,'')))>0
        )
    ) then
      raise exception 'FAIL: admin OTP RLS policy missing or incomplete on %.%',v_policy.tablename,v_policy.policyname;
    end if;
  end loop;
  raise notice 'PASS: all six Admin RLS policies require verified OTP';
end
$test$;
