-- Read-only regression assertions for 20261207061500 candidate default privileges.
-- Run on STAGING after applying the candidate migration. No DDL or ACL changes here.
DO $$
DECLARE
  v_anon oid := (SELECT oid FROM pg_roles WHERE rolname = 'anon');
  v_authenticated oid := (SELECT oid FROM pg_roles WHERE rolname = 'authenticated');
  v_public oid := 0;
  v_postgres oid := (SELECT oid FROM pg_roles WHERE rolname = 'postgres');
  v_public_schema oid := (SELECT oid FROM pg_namespace WHERE nspname = 'public');
BEGIN
  IF EXISTS (
    SELECT 1 FROM pg_default_acl d
    CROSS JOIN LATERAL aclexplode(d.defaclacl) a
    WHERE d.defaclrole = v_postgres AND d.defaclnamespace = v_public_schema
      AND d.defaclobjtype = 'r'
      AND a.grantee IN (v_anon, v_authenticated)
      AND a.privilege_type IN ('SELECT','INSERT','UPDATE','DELETE','TRUNCATE','REFERENCES','TRIGGER')
  ) THEN RAISE EXCEPTION 'FAIL: client table defaults remain'; END IF;

  IF EXISTS (
    SELECT 1 FROM pg_default_acl d
    CROSS JOIN LATERAL aclexplode(d.defaclacl) a
    WHERE d.defaclrole = v_postgres AND d.defaclnamespace = v_public_schema
      AND d.defaclobjtype = 'f'
      AND a.grantee IN (v_public, v_anon, v_authenticated)
      AND a.privilege_type = 'EXECUTE'
  ) THEN RAISE EXCEPTION 'FAIL: public/client function defaults remain'; END IF;

  -- Ensure existing application objects were not broadly revoked by default-ACL changes.
  IF NOT has_table_privilege('authenticated','public.profiles','SELECT')
     OR NOT has_table_privilege('authenticated','public.profiles','INSERT')
     OR NOT has_table_privilege('authenticated','public.profiles','UPDATE') THEN
    RAISE EXCEPTION 'FAIL: existing profile self-service grants changed';
  END IF;
  IF NOT has_table_privilege('authenticated','public.questions','INSERT')
     OR NOT has_table_privilege('authenticated','public.questions','UPDATE')
     OR NOT has_table_privilege('authenticated','public.questions','DELETE') THEN
    RAISE EXCEPTION 'FAIL: existing admin question CRUD grants changed';
  END IF;
  IF has_column_privilege('authenticated','public.questions','correct_answer','SELECT')
     OR has_column_privilege('authenticated','public.questions','explanation','SELECT')
     OR has_column_privilege('authenticated','public.questions','option_scores','SELECT') THEN
    RAISE EXCEPTION 'FAIL: sensitive question columns became readable';
  END IF;
END
$$;
