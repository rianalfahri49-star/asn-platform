-- Run on STAGING after 20261231100000_enforce_100_minute_cat_duration.sql.
do $test$
declare
  v_start text;
  v_submit text;
begin
  v_start := pg_catalog.pg_get_functiondef('public.start_exam_session(uuid[])'::regprocedure);
  v_submit := pg_catalog.pg_get_functiondef('public.submit_exam_session(uuid)'::regprocedure);

  if pg_catalog.position('6000' in v_start)=0 or pg_catalog.position('6600' in v_start)>0 then
    raise exception 'FAIL: CAT start deadline must cap at 6000 seconds';
  end if;
  if pg_catalog.position('6000' in v_submit)=0 or pg_catalog.position('6600' in v_submit)>0 then
    raise exception 'FAIL: CAT submitted duration must cap at 6000 seconds';
  end if;
  if pg_catalog.position('least(6000,pg_catalog.cardinality(p_question_ids)*60)' in v_start)=0 then
    raise exception 'FAIL: CAT start must use 60 seconds per question capped at 100 minutes';
  end if;
  raise notice 'PASS: CAT session deadline and submitted duration are capped at 100 minutes';
end
$test$;
