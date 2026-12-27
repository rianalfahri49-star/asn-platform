-- Static regression checks for the CAT submission RPC.
-- Run after 20261227190000_harden_submit_exam_attempt_scoring.sql in STAGING.
do $test$
declare
  v_function regprocedure := 'public.submit_exam_attempt(text,text,jsonb,integer)'::regprocedure;
  v_definition text;
  v_config text[];
begin
  select pg_get_functiondef(v_function), p.proconfig
    into v_definition, v_config
  from pg_proc p where p.oid = v_function;

  if not (COALESCE(v_config, ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]) then
    raise exception 'FAIL: submit_exam_attempt must use an empty search_path';
  end if;
  if position('q.option_scores' in v_definition) = 0 then
    raise exception 'FAIL: TKP option weights are not used';
  end if;
  if position('q.category = ''TKP''' in v_definition) = 0 then
    raise exception 'FAIL: category-specific scoring is missing';
  end if;
  if position('jsonb_array_elements' in v_definition) = 0 then
    raise exception 'FAIL: strict answer-shape validation is missing';
  end if;
  if not has_function_privilege('authenticated', v_function, 'EXECUTE') then
    raise exception 'FAIL: authenticated cannot submit';
  end if;
  if has_function_privilege('anon', v_function, 'EXECUTE') then
    raise exception 'FAIL: anon can submit';
  end if;
  raise notice 'PASS: CAT scoring, input validation, search_path and grants';
end
$test$;
