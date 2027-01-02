-- 20270101113817_enforce_admin_otp_rls_policies
-- Forward-only Production candidate stacked on PR #8 and dependent on the OTP
-- schema/helper migration. Validate on STAGING first. Never apply to Production
-- without explicit Master approval.
-- Existing public participant-read policies are unchanged.

-- Admin-wide reads of participant records must require a verified OTP session.
drop policy if exists "Admins can read all exam attempts" on public.exam_attempts;
create policy "Admins can read all exam attempts"
  on public.exam_attempts for select to authenticated
  using (
    (select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin'
    and (select private.is_admin_email_otp_verified())
  );

drop policy if exists "Admins can read all profiles" on public.profiles;
create policy "Admins can read all profiles"
  on public.profiles for select to authenticated
  using (
    (select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin'
    and (select private.is_admin_email_otp_verified())
  );

drop policy if exists "Admins can read payment orders" on public.payment_orders;
create policy "Admins can read payment orders"
  on public.payment_orders for select to authenticated
  using (
    (select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin'
    and (select private.is_admin_email_otp_verified())
  );

drop policy if exists "Admins can read subscriptions" on public.user_subscriptions;
create policy "Admins can read subscriptions"
  on public.user_subscriptions for select to authenticated
  using (
    (select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin'
    and (select private.is_admin_email_otp_verified())
  );

-- Admin CRUD on questions and learning materials is OTP-gated in both USING and
-- WITH CHECK, so an admin JWT without a verified session cannot read or mutate.
drop policy if exists "Admins can manage questions" on public.questions;
create policy "Admins can manage questions"
  on public.questions for all to authenticated
  using (
    (select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin'
    and (select private.is_admin_email_otp_verified())
  )
  with check (
    (select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin'
    and (select private.is_admin_email_otp_verified())
  );

drop policy if exists "Admins manage materials" on public.learning_materials;
create policy "Admins manage materials"
  on public.learning_materials for all to authenticated
  using (
    (select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin'
    and (select private.is_admin_email_otp_verified())
  )
  with check (
    (select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin'
    and (select private.is_admin_email_otp_verified())
  );

do $assertions$
declare
  v_policy record;
begin
  if to_regprocedure('private.is_admin_email_otp_verified()') is null then
    raise exception 'OTP verification helper is missing; apply the OTP infrastructure first';
  end if;
  if not has_function_privilege('authenticated','private.is_admin_email_otp_verified()','EXECUTE')
     or has_function_privilege('anon','private.is_admin_email_otp_verified()','EXECUTE') then
    raise exception 'OTP helper EXECUTE grants are incorrect';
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
      raise exception 'Admin OTP RLS policy missing or incomplete: %.%',v_policy.tablename,v_policy.policyname;
    end if;
  end loop;
end
$assertions$;
