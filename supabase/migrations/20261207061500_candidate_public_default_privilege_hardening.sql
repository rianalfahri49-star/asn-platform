-- 20261207061500_candidate_public_default_privilege_hardening
-- Forward-only candidate; scoped to objects created by the application migration owner.
-- Apply/test on STAGING only. Do not apply to PRODUCTION without Master approval.
-- Existing table/function ACLs are intentionally untouched.
-- Platform-managed supabase_admin defaults and sequence defaults are intentionally untouched.

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE ALL PRIVILEGES ON TABLES FROM anon, authenticated;

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC, anon, authenticated;

DO $$
DECLARE
  v_anon oid := (SELECT oid FROM pg_roles WHERE rolname = 'anon');
  v_authenticated oid := (SELECT oid FROM pg_roles WHERE rolname = 'authenticated');
  v_public oid := 0;
  v_postgres oid := (SELECT oid FROM pg_roles WHERE rolname = 'postgres');
  v_public_schema oid := (SELECT oid FROM pg_namespace WHERE nspname = 'public');
BEGIN
  IF EXISTS (
    SELECT 1
    FROM pg_default_acl d
    CROSS JOIN LATERAL aclexplode(d.defaclacl) a
    WHERE d.defaclrole = v_postgres
      AND d.defaclnamespace = v_public_schema
      AND d.defaclobjtype = 'r'
      AND a.grantee IN (v_anon, v_authenticated)
      AND a.privilege_type IN ('SELECT','INSERT','UPDATE','DELETE','TRUNCATE','REFERENCES','TRIGGER')
  ) THEN
    RAISE EXCEPTION 'Client table default privileges remain for postgres/public';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM pg_default_acl d
    CROSS JOIN LATERAL aclexplode(d.defaclacl) a
    WHERE d.defaclrole = v_postgres
      AND d.defaclnamespace = v_public_schema
      AND d.defaclobjtype = 'f'
      AND a.grantee IN (v_public, v_anon, v_authenticated)
      AND a.privilege_type = 'EXECUTE'
  ) THEN
    RAISE EXCEPTION 'Public/client function default EXECUTE remains for postgres/public';
  END IF;
END
$$;
