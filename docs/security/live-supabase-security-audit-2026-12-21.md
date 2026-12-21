# Live Supabase Security and Drift Audit — 21 December 2026

Repository: `rianalfahri49-star/asn-platform`  
Audit mode: read-only SQL, migration inventory, table metadata, effective privilege checks, policy inspection, and function-definition inspection.  
Projects:
- STAGING: `dnlrktjcgkpowzbmntss`
- PRODUCTION: `xrkrzzfcyobrcauxtzaj`

No SQL DDL/DML, migration, Edge Function deployment, secret change, or Production modification was performed.

## Executive decision

**P0 / NO-GO for Production admin operations and release.**

The Production project is missing the custom OTP schema and Edge Function while privileged admin RPCs remain executable by authenticated clients. The live Production function definitions do not enforce the intended OTP requirement consistently. In particular, `get_admin_questions()` checks only `app_metadata.role = admin`; `admin_list_students()` enforces OTP only if `public.admin_verified_sessions` exists, but that table is absent in Production. Production admin RLS policies also check admin role without OTP verification.

This is a verified configuration/authorization gap, not proof that an attacker can obtain the trusted admin role. Nevertheless, a valid admin JWT can reach the privileged RPC surface without the intended second factor at the database layer.

## Migration inventory

| Project | Migration records |
|---|---:|
| STAGING | 23 |
| PRODUCTION | 19 |

STAGING contains the OTP migration and later staging-only privilege hardening records. PRODUCTION does not contain the OTP migration or the later admin analytics migration. Do not blindly replay STAGING migrations to Production: histories have different timestamps and Production includes its own security hardening migrations.

Notable STAGING-only records absent from Production:
- `20261202120028 admin_email_otp`
- `20261202120039 admin_read_analytics`
- `20261209145417 staging_postgres_sequence_default_acl`
- Additional staging-only security-hardening migration records.

Production has its own records including `20261205181758 production_privilege_remediation_20261206`; that does not establish that all effective/default ACLs are least-privilege.

## Tables and RLS

STAGING reports 9 public application tables; all have RLS enabled:
- questions (110 rows)
- profiles (0)
- exam_attempts (0)
- learning_materials (13)
- payment_orders (0)
- user_subscriptions (0)
- admin_email_otp_challenges (0)
- admin_verified_sessions (0)
- user_study_activity (0)

PRODUCTION reports 7 public application tables; all have RLS enabled:
- questions (0 rows)
- profiles (0)
- exam_attempts (0)
- learning_materials (0)
- payment_orders (0)
- user_subscriptions (0)
- user_study_activity (0)

Row counts are the Supabase table metadata returned at audit time; they are not a substitute for a business-level content acceptance test. Production currently reports no question or material rows, so public candidate content is not proven available there.

## OTP and admin authorization

### STAGING
- Edge Function `admin-email-otp`: ACTIVE, version 1, `verify_jwt=true`.
- OTP challenge and verified-session tables exist and have RLS enabled.
- Client table privileges on those two OTP tables are false for anon and authenticated.
- Admin RLS policies on exam attempts, learning materials, payment orders, profiles, questions and subscriptions require both trusted admin role and `private.is_admin_email_otp_verified()`.
- `admin_list_students()` and `get_admin_questions()` definitions check role and verified OTP session.
- This proves deployed configuration and source-level enforcement, not real email delivery or successful OTP/revocation E2E.

### PRODUCTION
- No `admin-email-otp` Edge Function is registered.
- No `admin_email_otp_challenges` or `admin_verified_sessions` table exists.
- Admin RLS policies for exam attempts, learning materials, payment orders, profiles, questions and subscriptions check `app_metadata.role = admin` but do not require OTP verification.
- `get_admin_questions()` checks admin role only.
- `admin_list_students()` conditionally checks OTP only when `admin_verified_sessions` exists. Since it is absent, the function skips the OTP check.
- Both RPCs are executable by `authenticated` according to the function ACL.
- Production admin UI may fail closed because its client invokes the missing OTP function, but direct RPC authorization is not equivalently enforced in the database.

**Required:** design and review a Production-compatible OTP rollout and a database-side fail-closed policy for every admin RPC/RLS path. Do not deploy or apply without separate explicit Production approval, compatibility review across Website Admin and APK Admin, and successful staging E2E.

## Effective table privileges and default ACL

All seven Production application tables have RLS enabled, but RLS is not forced. Effective ACL inspection shows broad client privileges remain on several tables. Examples include anon INSERT/UPDATE/DELETE on exam_attempts, learning_materials, payment_orders, questions and user_subscriptions; authenticated also has broad DML on several tables. Policies currently constrain many of these operations, but broad grants enlarge the attack surface and make future policy mistakes more consequential.

The Production `postgres` default ACL for public tables and functions still grants anon/authenticated broad privileges. The `supabase_admin` default ACL is platform-managed and must not be changed without documented Supabase guidance and evidence about object ownership. STAGING has a narrower `postgres` default ACL and per-table client grants are more constrained.

No public sequences were returned by the current metadata query in either project.

**Required:** build a full role × table × column × function × default-creator privilege matrix; validate the intended client operations; prepare forward-only STAGING candidates and negative tests. Do not run a blanket revoke and do not copy STAGING ACL changes into Production without a reviewed migration and compatibility proof.

## SECURITY DEFINER and Security Advisor

Current Advisor warnings include:
- STAGING: public callable SECURITY DEFINER leaderboard function; 5 authenticated SECURITY DEFINER RPCs; 7 RLS initplan warnings; 6 multiple permissive policy warnings.
- PRODUCTION: same public leaderboard and 5 authenticated SECURITY DEFINER RPC warning categories; leaked-password protection disabled; 6 multiple permissive policy warnings.

These warnings require function-by-function review. The public leaderboard may be intentional and returns opt-in aggregated display names/scores. Authenticated RPCs require review of their exact role, ownership, OTP, and argument checks. Do not blanket revoke client EXECUTE on RPCs that the applications intentionally use.

## CAT submit and persistence

Live function definitions confirm:
- Production `submit_exam_attempt()` validates answer shape and question availability and computes TKP option scores, but creates a new attempt on each invocation; no idempotency key is accepted.
- The `is_marked` field is accepted in JSON but is not persisted in the saved answers object.
- STAGING `submit_exam_attempt()` also creates a new attempt per call and does not persist `is_marked`.
- Neither project currently provides the server-authoritative session/deadline/draft contract required for robust CAT resume and deadline enforcement.

These are shared-backend contract issues and require Master coordination across Website User and APK User before schema/RPC changes.

## Required acceptance work

1. Production OTP migration/Edge Function rollout proposal; no execution yet.
2. Close conditional OTP bypass in `admin_list_students`; enforce OTP on `get_admin_questions` and all admin policies/RPCs.
3. Verify STAGING-only Resend secrets through the Supabase Dashboard owner; do not share values in chat.
4. Real OTP tests: send, wrong, expired, replayed, rate-limited, concurrent verify, logout, revoked session, expired session.
5. Negative authorization tests for anon, ordinary authenticated participant, unverified admin, verified admin, and cross-user IDs.
6. Effective ACL/default ACL candidate with regression tests; no blanket revoke.
7. CAT idempotency, server-authoritative deadline, draft persistence, and `is_marked` contract approved across clients.
8. Seed and validate the Production content bank only after explicit release and content approval.

## Evidence and limitations

- Read-only migration, table, issue/advisor, Edge Function, policy, ACL, default ACL, and function-definition queries were executed against both project IDs on 21 December 2026.
- No credentials, secret values, user PII, or answer records were read.
- No live Auth identity, OTP email, payment, CAT attempt, or cross-account E2E was executed.
- Supabase Advisor warnings are not all vulnerabilities; each needs context and function-level review.
- No Production changes were made.
