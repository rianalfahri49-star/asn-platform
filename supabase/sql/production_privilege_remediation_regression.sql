-- Read-only regression assertions for candidate production privilege remediation.
-- Run against staging after the migration. This script does not change schema or grants.
do $$
declare c record;
begin
  if has_table_privilege('anon','public.exam_attempts','SELECT') then
    raise exception 'FAIL anon.exam_attempts SELECT';
  end if;
  for c in select column_name from information_schema.columns
    where table_schema='public' and table_name='exam_attempts'
  loop
    if has_column_privilege('anon','public.exam_attempts',c.column_name,'SELECT') then
      raise exception 'FAIL anon.exam_attempts.% SELECT', c.column_name;
    end if;
  end loop;

  if has_table_privilege('authenticated','public.profiles','DELETE')
     or has_table_privilege('anon','public.profiles','DELETE') then
    raise exception 'FAIL client profiles DELETE';
  end if;
  if has_table_privilege('authenticated','public.questions','TRUNCATE')
     or has_table_privilege('anon','public.questions','TRUNCATE') then
    raise exception 'FAIL client questions TRUNCATE';
  end if;

  if has_table_privilege('authenticated','public.payment_orders','SELECT')
     or has_table_privilege('anon','public.payment_orders','SELECT') then
    raise exception 'FAIL table-level payment_orders SELECT';
  end if;
  for c in select column_name from information_schema.columns
    where table_schema='public' and table_name='payment_orders'
  loop
    if c.column_name in ('id','user_id','order_id','package_id','amount','status','created_at','paid_at') then
      if not has_column_privilege('authenticated','public.payment_orders',c.column_name,'SELECT') then
        raise exception 'FAIL allowlisted payment column %', c.column_name;
      end if;
    elsif has_column_privilege('anon','public.payment_orders',c.column_name,'SELECT')
       or has_column_privilege('authenticated','public.payment_orders',c.column_name,'SELECT') then
      raise exception 'FAIL blocked payment column %', c.column_name;
    end if;
    if has_column_privilege('anon','public.payment_orders',c.column_name,'SELECT') then
      raise exception 'FAIL anon payment column %', c.column_name;
    end if;
  end loop;

  if not has_table_privilege('authenticated','public.profiles','INSERT')
     or not has_table_privilege('authenticated','public.profiles','UPDATE')
     or not has_table_privilege('authenticated','public.exam_attempts','SELECT')
     or not has_table_privilege('authenticated','public.questions','INSERT')
     or not has_table_privilege('authenticated','public.questions','UPDATE')
     or not has_table_privilege('authenticated','public.questions','DELETE') then
    raise exception 'FAIL required participant/admin table grants';
  end if;
end
$$;
