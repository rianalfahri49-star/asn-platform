-- Candidate forward-only correction: enforce the approved 100-minute CAT duration.
-- Apply to STAGING only after review; do not apply to Production without Master approval.
do $migration$
declare
  v_start text;
  v_submit text;
begin
  v_start := pg_catalog.pg_get_functiondef('public.start_exam_session(uuid[])'::regprocedure);
  v_submit := pg_catalog.pg_get_functiondef('public.submit_exam_session(uuid)'::regprocedure);

  if pg_catalog.position('6600' in v_start)=0 or pg_catalog.position('6600' in v_submit)=0 then
    raise exception 'Expected 110-minute duration literals were not found; refusing an unexpected function definition';
  end if;
  if pg_catalog.position('6000' in v_start)>0 or pg_catalog.position('6000' in v_submit)>0 then
    raise exception 'A 100-minute duration literal already exists; inspect the current definitions before applying';
  end if;

  execute pg_catalog.replace(v_start,'6600','6000');
  execute pg_catalog.replace(v_submit,'6600','6000');
end
$migration$;
