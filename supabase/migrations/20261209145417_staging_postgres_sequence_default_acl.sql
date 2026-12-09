-- Staging-only candidate: remove broad default sequence privileges from client roles
-- for future public-schema sequences created by postgres.
-- Existing sequences are not modified. service_role and supabase_admin defaults are preserved.
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE ALL PRIVILEGES ON SEQUENCES FROM anon, authenticated;
