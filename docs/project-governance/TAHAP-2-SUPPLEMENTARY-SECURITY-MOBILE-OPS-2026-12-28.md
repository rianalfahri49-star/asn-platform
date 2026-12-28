# Stage 2 — Supplementary security, mobile and operational evidence

**Date:** 28 December 2026  
**Scope:** Read-only catalog queries and browser QA. No DDL, grants, policies, auth settings, backup settings or Production data changed.

## 1. Mobile QA attempt

Requested viewport: 390×844 CSS px. The browser automation environment could not set device emulation or resize the viewport. The actual browser remained desktop width (estimated 1366–1500 px; exact dimensions unavailable). Therefore all five routes are **NOT TESTED on mobile**:
- /
- /materi
- /latihan
- /simulasi
- /peringkat

Do not infer responsive correctness from the desktop pass. Repeat with Chrome DevTools/device emulation or a real device.

## 2. Supabase project health

Both projects report ACTIVE_HEALTHY:
- Production `xrkrzzfcyobrcauxtzaj`, ap-southeast-1, PostgreSQL 17.12.0.000
- Staging `dnlrktjcgkpowzbmntss`, ap-southeast-1, PostgreSQL 17.12.0.002

Health advisor returned zero lints for both projects.

## 3. Admin OTP production/staging discrepancy — P0

Read-only catalog inspection found:
- Production does not contain `public.admin_email_otp_challenges` or `public.admin_verified_sessions` (catalog query returned no rows).
- Production `admin_list_students` checks for `admin_verified_sessions` only if the table exists. If absent, it proceeds on admin role claim alone. Its EXECUTE ACL includes authenticated.
- Production `get_admin_questions` requires only `app_metadata.role = admin`; it does not require OTP. Its EXECUTE ACL includes authenticated.
- Production `admin_list_students` and `get_admin_questions` use SECURITY DEFINER. The former sets an empty search_path; the latter sets `public, pg_temp`.
- Staging has both OTP tables with RLS enabled and no policies. Catalog ACLs show only postgres and service_role table privileges; no anon/authenticated table grants were present in the effective grants result.
- Staging `admin_list_students` and `get_admin_questions` call `private.is_admin_email_otp_verified()` unconditionally after checking admin role. Their function search_path is empty.

**Conclusion:** Production does not enforce the same mandatory OTP gate verified in Staging. This is a confirmed P0 release blocker, not merely an advisor warning. Do not expose Admin functions to production users until owner-approved migration and positive/negative authenticated E2E prove OTP enforcement. Do not apply grants/revokes or migrations as part of this read-only audit.

## 4. SECURITY DEFINER review

Production advisor snapshot (28 Dec 2026):
- 1 anon-callable SECURITY DEFINER function: `get_leaderboard()`
- 5 authenticated-callable SECURITY DEFINER functions: `admin_list_students`, `get_admin_questions`, `get_exam_review`, `get_leaderboard`, `submit_exam_attempt`
- Leaked password protection is disabled.

Staging:
- 1 anon-callable SECURITY DEFINER function: `get_leaderboard()`
- 9 authenticated-callable SECURITY DEFINER functions, including the CAT session RPCs.
- Two OTP tables are RLS-enabled with no policies; observed ACLs limit direct table access to postgres/service_role.

These advisor findings alone do not prove exploitable vulnerabilities. Function-body review confirms several functions contain user/admin checks and owner scoping. Nevertheless, all exposed SECURITY DEFINER functions need a complete per-function review of search_path, grants, caller identity, ownership, row scoping, data returned and positive/negative JWT tests. In particular, the production OTP bypass above is confirmed. Do not mass-revoke EXECUTE because Website User CAT/leaderboard and Admin clients depend on RPCs.

## 5. Backup/restore and rollback evidence

Project metadata and advisor APIs do not expose enough information to verify backup retention, PITR entitlement, most recent successful backup, or tested RTO/RPO. No restore or rollback was attempted. Status remains **UNVERIFIED / OWNER EVIDENCE REQUIRED**. Obtain dashboard evidence and perform a restore drill in an isolated target before release; do not test by restoring over Production.

## 6. CI and test coverage

The Stage 2 documentation commit had no pull_request workflow run returned for its SHA at the time queried. Root `package.json` scripts include only `dev`, `build`, `start`, and `lint`; no dedicated Lighthouse, accessibility, or browser-test script is declared there. This does not exclude external checks or workflow files elsewhere in the repository. Confirm the intended CI trigger and add/enable coverage in a separate reviewed change.

## 7. Current gate

- Desktop public-route visual QA: PASS (five routes; guest views for practice/simulation).
- Mobile responsive QA: NOT TESTED (viewport capability unavailable).
- Automated accessibility/keyboard/screen reader: NOT TESTED.
- Production Admin OTP: FAIL / P0.
- Backup retention/PITR/restore drill: UNVERIFIED.
- Full authenticated CAT/Admin/payment E2E: NOT TESTED.
- Production release: **NO-GO**.

## Recommended order

1. P0: Implement and verify mandatory Production Admin OTP with owner-approved migration, sender configuration and authenticated negative/positive tests.
2. P0: Finish server-authoritative CAT across Website User and APK User; verify authenticated E2E and idempotency.
3. P1: Review ACL/RLS/RPC permissions function-by-function; do not bulk revoke.
4. P1: Prove backups, isolated restore and rollback with measured RTO/RPO.
5. P2: Run mobile and accessibility tests in an actual device-emulation environment; run Lighthouse/CWV and define budgets.
6. P2: Complete payment webhook idempotency/replay/reconciliation E2E.
