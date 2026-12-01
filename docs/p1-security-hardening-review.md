# P1 Security Hardening — Initial Audit & Review Plan

**Status:** P1 in progress. This branch is based on PR #4 head `78b22442ef54aabab3e5e4fd5e6036ed437246d8`.
**Production:** no changes made. No migration applied. No Edge Function deployed. No PR merged.
**Scope approval:** Master Chat approved preparing grants/RLS and RPC hardening in a branch, migration source audit, and non-production OTP test preparation.

## Executive findings

### High risk

1. **Admin OTP is not enforced by production database yet.** Production has neither `public.admin_email_otp_challenges` nor `public.admin_verified_sessions`; the Edge Function is not deployed. Current admin-only RPCs/policies use trusted `app_metadata.role=admin` but are not yet OTP-gated. The UI's OTP flow is not a backend security boundary.
2. **Excessive table and column grants.** `anon` has table-level write/administrative privileges on application tables including profiles, exam attempts, questions/materials, payment orders, and subscriptions. Independent column-level grants also allow `anon` to INSERT/UPDATE/REFERENCES sensitive question columns (`correct_answer`, `explanation`, `option_scores`) and to SELECT private columns such as `exam_attempts.answers` and `payment_orders.provider_payload`. These paths are currently blocked by RLS where no anon policy exists, but the grants violate least privilege and increase the impact of a future policy regression. `authenticated` has unnecessary TRUNCATE/REFERENCES/TRIGGER and direct DML on exam/payment/subscription tables. RLS does not govern TRUNCATE.
3. **Migration source reconciliation incomplete.** Supabase has 18 records; branch has 17 SQL migration files. Seven DB record names have no one-to-one filename match:
   - `harden_function_permissions`
   - `secure_cat_exam_submission`
   - `validate_empty_cat_answer_payload`
   - `protect_question_answer_keys`
   - `limit_question_column_visibility`
   - `hide_question_explanations_from_candidates`
   - `admin_student_directory`

   Several may be bundled in later migrations. The exact SQL source for each must be reconstructed from Git history, PRs, and live catalog state. Do not replay or delete them.

### Medium risk

4. Several SECURITY DEFINER functions still use `search_path=public` or `public, pg_temp`: `apply_payment_notification`, `get_admin_questions`, `get_exam_review`, `get_leaderboard`, `handle_new_user`, `record_exam_daily_activity`, and `submit_exam_attempt`. Their function bodies were inspected and application/auth relations are schema-qualified, so pinning `search_path='' ` is proposed.
5. Supabase Security Advisor reports leaked-password protection disabled. Needs separate review of Auth settings and impact on sign-up/password-reset.
6. Website Admin's question page reads questions through `get_admin_questions()`, but its create/update/delete/import actions use direct table DML. This remains dependent on the admin-only RLS policy and must become OTP-gated together with APK Admin. The RPC currently omits `option_scores`; admin TKP scoring workflows need a separate contract review before changing its return signature.
7. OTP session revocation on logout is not implemented. The Edge Function has `send`, `verify`, and `status` actions only; Website Admin and APK Admin sign out without deleting the `admin_verified_sessions` row. Backend access is still bounded by JWT validity and the 8-hour OTP session expiry, but explicit revoke-on-logout should be added and tested before P1 sign-off.

## Current positive controls

- RLS is enabled on the reviewed public application tables.
- `questions.correct_answer`, `questions.explanation`, and `questions.option_scores` are not directly selectable by `anon` or `authenticated` according to column-privilege checks. However, `anon` still has column-level INSERT/UPDATE/REFERENCES grants on those fields; the review SQL explicitly revokes these.
- `get_admin_questions()` denies non-admin JWT role and its EXECUTE grant is not public/anon.
- `get_exam_review(uuid)` checks that the attempt belongs to `auth.uid()`.
- `submit_exam_attempt(...)` requires an authenticated user, validates payload structure, question IDs, duplicate IDs, and scores.
- `get_leaderboard()` is intentionally executable by anon/authenticated and filters to profiles that opted in.
- Admin Website and APK code call the same `admin-email-otp` Edge Function and Supabase project; APK does not contain service-role/Resend/pepper secrets.

## Migration reconciliation — current map

| DB version | DB name | Repository file candidate | Status |
|---|---|---|---|
| 20261117163336 | bank_soal | 202611170001_bank_soal.sql | name/version mapping |
| 20261117163339 | platform_core | 202611170002_platform_core.sql | name/version mapping |
| 20261117163341 | premium_access | 202611170003_premium_access.sql | name/version mapping |
| 20261117163343 | seed_starter_content | 202611170004_seed_starter_content.sql | name/version mapping |
| 20261117163345 | payment_atomic | 202611170005_payment_atomic.sql | name/version mapping |
| 20261117163347 | admin_transactions | 202611170006_admin_transactions.sql | name/version mapping |
| 20261117163349 | seed_pppk_materials | 202611170007_seed_pppk_materials.sql | name/version mapping |
| 20261117163408 | harden_function_permissions | no exact file | reconstruct source |
| 20261119003144 | secure_cat_exam_submission | no exact file | reconstruct source |
| 20261119003331 | validate_empty_cat_answer_payload | no exact file | reconstruct source |
| 20261119003556 | protect_question_answer_keys | no exact file | reconstruct source |
| 20261119003612 | limit_question_column_visibility | no exact file | reconstruct source |
| 20261119003651 | hide_question_explanations_from_candidates | no exact file | reconstruct source |
| 20261122153349 | admin_student_directory | `202611220004_admin_student_directory.sql` exists on `feat/admin-mobile-flutter` only | source recovered from sibling branch; compare exact contents against live function and restore to canonical migration set after review |
| 20261124023656 | tighten_admin_question_policy | 202611240001_tighten_admin_question_policy.sql | name/version mapping |
| 20261124023756 | optimize_auth_rls_predicates | 202611240002_optimize_auth_rls_predicates.sql | name/version mapping |
| 20261124023804 | finalize_admin_rls_initplan | 202611240003_finalize_admin_rls_initplan.sql | name/version mapping |
| 20261126005040 | student_daily_goal_and_streak | 202611260001_student_daily_goal_and_streak.sql | name/version mapping |

The OTP file `202611240004_admin_email_otp.sql` and analytics file `202611280001_admin_read_analytics.sql` are staged repository files, not among the 18 production migration records. Do not apply them as part of this audit. The `admin_student_directory` migration source was recovered from the older `feat/admin-mobile-flutter` branch; it is not present in the current PR #4 integration branch. The other six unmatched DB migration names still have no exact source file in the inspected branches or commit-message search.

## Proposed grants policy

- `anon`: remove all table-level and column-level write/administer privileges. Remove column-level reads from participant-private tables. Retain only public SELECT paths already required for published free questions/materials, subject to existing column grants and RLS.
- `authenticated`: keep profile SELECT/INSERT/UPDATE for own profile; keep SELECT on own attempts/subscriptions; restrict payment-order SELECT to the eight fields used by the transaction UI (excluding raw `provider_payload`); remove direct writes to attempts, orders, subscriptions; keep question/material CRUD for admin-only RLS; remove TRUNCATE/REFERENCES/TRIGGER and unnecessary column-level REFERENCES.
- Keep existing RLS policies unless their authorization is being deliberately replaced with OTP-gated versions after OTP tests.
- Payment/subscription writes remain server-side only. Website remains free-only; no checkout is introduced.

## Proposed RPC hardening

The review SQL now removes both table-level and independent column-level grants. It also removes access to raw `payment_orders.provider_payload` for client roles (not used by the current admin transaction UI) and pins all public SECURITY DEFINER functions to an empty search_path. `admin_list_students(text,integer,integer)` already has an empty search_path. No function body/return contract is changed in this pass. EXECUTE grants are preserved: anon access to opt-in leaderboard only; authenticated access to student/admin RPCs as currently defined; server-only payment/OTP helpers remain service-role only.

## OTP test plan (non-production only)

1. Admin password sign-in → OTP challenge issued to verified admin email.
2. Correct 6-digit OTP accepted once; second use rejected.
3. Expired OTP (>5 minutes) rejected.
4. Wrong OTP attempts 1–5 increment atomically; attempt 6 blocked.
5. Resend cooldown (60 seconds) and account rate limit (5/15 minutes) enforced across sessions.
6. Non-admin cannot send, verify, or query OTP status.
7. Admin with password but no verified session is denied at RPC and RLS boundaries.
8. Admin with verified session can access allowed admin RPC/table operations.
9. Expired/revoked session denied in Website Admin and APK Admin.
10. Verify logout revokes the current verified-session row; token refresh, new auth session, and concurrent OTP verify attempts.
11. Verify APK and website use identical Edge Function and session row, with no duplicate OTP implementation.

## Validation and rollout gates

- No migration applied and no Edge Function deployed by this branch.
- Run SQL review only in a disposable staging project; the supplied script ends with ROLLBACK.
- Verify all candidate/student CRUD and admin CRUD flows after grant changes.
- Re-run Supabase Security Advisor and table/function privilege checks.
- Obtain separate Master Chat approval before production migration, secrets, Edge Function deployment, PR merge, or production promotion.
