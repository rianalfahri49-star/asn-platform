# P1 Security Hardening — Follow-up Review

**Status:** P1 IN PROGRESS. PR #8 remains draft and unmerged.
**Branch:** `feature/p1-security-hardening`, based on PR #4 branch `feature/admin-console-integration`.
**Production safety:** no SQL executed; no migration applied; no Edge Function deployed; no production secret/config changed.
**Approval:** Master Chat approved preparing grants/RPC changes in a branch, migration audit, and non-production OTP testing only.

## 1. Seven application tables and scope

The production catalog contains exactly these seven application tables in `public`:

| Table | Current purpose/access | Treatment in review SQL |
|---|---|---|
| `questions` | Published free questions for participants; admin CRUD; answer-key columns restricted | Preserve public safe-column SELECT; remove anon writes; preserve authenticated CRUD grants but RLS must require verified admin OTP |
| `learning_materials` | Published free materials and active-subscriber premium content; admin CRUD | Preserve public published/free SELECT; remove anon writes; preserve authenticated CRUD grants but OTP-gate admin RLS |
| `profiles` | Own profile read/insert/update; admin read | Remove all anon grants; preserve own-profile CRUD/read and admin read through RLS; no client DELETE |
| `exam_attempts` | Own attempt reads; admin reads; writes through `submit_exam_attempt()` | Remove anon access and all client DML; preserve authenticated SELECT under owner/admin RLS |
| `payment_orders` | Own order reads; admin transaction reads; server-side payment writes | Remove anon access and client writes; clear table-level AND all column-level SELECT before granting exactly eight columns to authenticated |
| `user_subscriptions` | Own subscription reads; admin reads; server-side updates | Remove anon access and client writes; preserve authenticated SELECT under owner/admin RLS |
| `user_study_activity` | Participant reads own study activity; trigger writes | Remove anon access and all authenticated writes; preserve authenticated SELECT under owner RLS |

**Why `user_study_activity` was missing previously:** it was introduced by the later `202611260001_student_daily_goal_and_streak.sql` migration, after the original six-table review SQL was drafted. The omission is corrected in PR #8. It has no admin policy and is intentionally not made readable to administrators in this pass.

### Payment order SELECT allowlist

The current `app/admin/data-view.tsx` transaction query selects exactly:
`id, user_id, order_id, package_id, amount, status, created_at, paid_at`.

The review SQL now:
1. revokes table-level SELECT from `anon` and `authenticated`;
2. dynamically revokes SELECT on every payment-order column from both roles;
3. grants SELECT on only those eight fields to `authenticated`;
4. asserts that no other column SELECT grant remains and that `provider_payload` is unreadable to both client roles.

No `SELECT *` is used by the transaction view.

## 2. Sensitive column assertions

The review SQL now explicitly asserts:

- `questions.correct_answer`, `questions.explanation`, `questions.option_scores`: no direct SELECT for `anon` or `authenticated`. Authenticated question INSERT/UPDATE remains available only for admin RLS, which is OTP-gated by the staged migration.
- `exam_attempts.answers`: no anon SELECT or writes; authenticated SELECT is retained for own-attempt review and is row-limited by RLS; authenticated direct writes are denied.
- `payment_orders.provider_payload`: no SELECT or client writes for either `anon` or `authenticated`.
- All anonymous column-level INSERT/UPDATE/REFERENCES grants are removed across all seven tables.
- All authenticated column-level INSERT/UPDATE/REFERENCES grants are removed from attempts, payment orders, subscriptions, and study activity.

These are SQL privilege assertions. The corresponding owner/non-owner row-isolation tests still require staging.

## 3. SECURITY DEFINER audit — complete inventory

The database inventory found 14 SECURITY DEFINER functions outside system catalogs:

### Application-owned functions in `public`

All eight are owned by `postgres`. Application table and Auth references in their bodies are schema-qualified (`public.*`, `auth.*`); built-ins resolve from implicit `pg_catalog`. The review SQL pins all eight to `search_path = ''`.

| Function | EXECUTE audience in production | Authorization / data boundary | Review |
|---|---|---|---|
| `admin_list_students(text,integer,integer)` | authenticated, service_role | trusted `app_metadata.role=admin`; reads `auth.users`, profiles, attempts; old OTP check was conditional and fail-open | Fixed in staged OTP migration to require `private.is_admin_email_otp_verified()` unconditionally |
| `get_admin_questions()` | authenticated, service_role | trusted app_metadata admin role; returns answer key and explanation | OTP check already present in staged OTP migration; empty search_path in review |
| `get_exam_review(uuid)` | authenticated, service_role | requires auth.uid and selects attempt only where `exam_attempts.user_id=auth.uid()` | Owner-bound participant RPC; no admin OTP needed |
| `submit_exam_attempt(text,text,jsonb,integer)` | authenticated, service_role | requires auth.uid; validates payload, IDs, duplicates, eligible published/free questions, score and duration; writes attempt for auth.uid | Intentional privileged participant RPC; no answer key returned |
| `get_leaderboard()` | anon, authenticated, service_role | returns only aggregate results for profiles with `show_on_leaderboard=true` | Intentional public opt-in endpoint; Advisor warning retained as documented exception |
| `apply_payment_notification(text,text,jsonb)` | service_role only | mutates pending order and creates subscription; no client EXECUTE | Server-only; payment-provider signature must be verified by trusted webhook before this RPC is called |
| `handle_new_user()` | service_role only | trigger function creates profile for NEW auth user; copies only display name metadata | Trigger-only use; no client EXECUTE |
| `record_exam_daily_activity()` | service_role only | trigger function updates activity for NEW exam attempt | Trigger-only use; no client EXECUTE |

### Supabase-managed functions

| Schema | Functions | Owner/search_path | Treatment |
|---|---|---|---|
| `pgbouncer` | `get_auth(text)` | `supabase_admin`, empty search_path | Managed; no anon/auth/service EXECUTE |
| `storage` | `protect_active_lifecycle_states()`, `reconcile_lifecycle_state(text,boolean)`, `wake_lifecycle_state()` | `supabase_storage_admin`, search_path pinned to `pg_catalog` | Managed; no client EXECUTE |
| `vault` | `create_secret(...)`, `update_secret(...)` | `supabase_admin`, search_path `pg_catalog, pg_temp` | Managed; no anon/auth EXECUTE; not modified |

No custom `private` SECURITY DEFINER function exists in production yet. The staged OTP migration adds `private.is_admin_email_otp_verified()` with empty search_path, explicit role/session/expiry checks, and EXECUTE only for authenticated (needed by RLS policies). The schema is not exposed through the Data API.

### EXECUTE grants and Supabase Advisor

Current production Security Advisor results:
- 1 anon SECURITY DEFINER warning: `get_leaderboard()` — intentional opt-in public leaderboard.
- 5 authenticated SECURITY DEFINER warnings: `admin_list_students`, `get_admin_questions`, `get_exam_review`, `get_leaderboard`, `submit_exam_attempt`. These are intentional client RPCs with explicit authorization/ownership boundaries; the admin RPCs are OTP-gated in the staged migration.
- 1 leaked-password-protection warning: Auth leaked-password protection is disabled.

The review SQL asserts no anon EXECUTE for privileged admin/student/payment RPCs, no public EXECUTE on them, and server-only execution for payment notification. The public leaderboard is explicitly allowlisted. Advisor warnings are not treated as automatically exploitable; the function-specific checks above determine intended audience and data boundary.

## 4. OTP: backend enforcement and logout

The staged `202611240004_admin_email_otp.sql` migration already creates OTP challenge/session tables and OTP-gated RLS policies for admin reads/CRUD on:
- profiles
- exam_attempts
- questions
- learning_materials
- payment_orders
- user_subscriptions

Follow-up corrections in PR #8:
1. `private.is_admin_email_otp_verified()` is fail-closed: non-admin role, missing/invalid session_id, missing session row, or expired session returns false.
2. `admin_list_students()` now unconditionally calls the OTP helper. The old `to_regclass(...)` conditional was a fail-open bypass.
3. `get_admin_questions()` retains explicit role + OTP checks because SECURITY DEFINER bypasses RLS.
4. `202611280001_admin_read_analytics.sql` previously recreated profile/attempt admin policies with role-only checks after the OTP migration. PR #8 corrects those later policies to retain OTP checks.
5. Edge Function `admin-email-otp` now has a `logout` action that consumes outstanding challenges for the current user/session and deletes the matching verified-session row.
6. Website Admin uses a shared `signOutAdmin()` helper for dashboard, questions, materials, and the “use another account” flow. It requires successful server-side revocation before Auth sign-out.
7. APK Admin `AdminAuthService.signOut()` calls the same Edge Function logout action before Auth sign-out.

OTP policy remains: six digits, five-minute challenge, one-time consumption, maximum five failed attempts, 60-second resend cooldown, five requests per 15 minutes, and verified session expiry after eight hours.

`user_study_activity` is participant-only and has no admin policy. No extra admin operation is introduced for it.

## 5. Historical migration source reconstruction

The six previously unmatched SQL sources were recovered exactly from `supabase_migrations.schema_migrations.statements` in production. Each record had one statement. Exact text is archived under `supabase/recovered_migrations/`, outside the active migrations directory.

| Applied version | Ledger name | Recovery status |
|---|---|---|
| 20261117163408 | `harden_function_permissions` | Exact SQL recovered |
| 20261119003144 | `secure_cat_exam_submission` | Exact SQL recovered |
| 20261119003331 | `validate_empty_cat_answer_payload` | Exact SQL recovered |
| 20261119003556 | `protect_question_answer_keys` | Exact SQL recovered |
| 20261119003612 | `limit_question_column_visibility` | Exact SQL recovered |
| 20261119003651 | `hide_question_explanations_from_candidates` | Exact SQL recovered |

The additional `admin_student_directory` source is recovered from the existing sibling branch `feat/admin-mobile-flutter` and archived separately. Its filename timestamp differs from the applied DB ledger version; this provenance difference is documented.

**Important:** recovered SQL is historical evidence, not a migration to replay. Some functions/policies were later changed. The archive must not be copied into `supabase/migrations/` or run. No replacement migration was guessed or created.

## 6. Staging test plan — not yet executed

The only connected project is production. No staging project/branch has been created because Supabase quoted a nonzero development-branch cost of **US$0.01344/hour** (about **US$9.80 for 30 days** if left running continuously). Creation requires user confirmation of the Plutonium organization and acceptance of this cost. No production secret will be copied; staging will use its own generated keys and separate email sender/OTP pepper secrets.

Required staging tests:
1. Candidate anon: published/free question and material safe columns only; no answer-key SELECT, no private profile/attempt/order/subscription/activity access.
2. Candidate authenticated: own profile and own attempt/order/subscription/activity only; other users' rows denied.
3. Candidate: `answers` read only for own attempt; direct attempt DML denied; submit RPC writes only under auth.uid.
4. Candidate: cannot execute admin RPCs or admin table operations.
5. Admin role without OTP: deny student directory RPC, question-key RPC, admin SELECT and admin CRUD across every admin policy.
6. Admin role with wrong/missing/invalid session ID: deny.
7. Admin with valid OTP session: allowed operations succeed; non-admin remains denied.
8. Expired OTP challenge: verify fails and no session row is created.
9. Expired verified session: status false and every admin RPC/RLS operation denied.
10. Logout: outstanding challenge consumed and verified session row deleted; reuse of same access token is denied at RPC/RLS.
11. One-time OTP: concurrent/double verification cannot create multiple successful sessions; used challenge cannot replay.
12. Rate limits: five wrong attempts, resend cooldown, and account-level request limit.
13. Website Admin and APK Admin use the same Edge Function, challenge table, and verified session row.
14. Run Security Advisor on staging; classify remaining intentional SECURITY DEFINER warnings and confirm no critical/high findings.
15. Test CRUD peserta/admin, question/material CRUD, transaction list (eight-column SELECT), and candidate exam submit/review end-to-end.

## 7. Current execution and rollout boundaries

- Grant/RPC review SQL updated for all seven tables and sensitive columns; not executed.
- Six migration sources recovered and archived; not replayed.
- OTP migration, analytics migration, Edge Function and client logout paths updated in PR #8 branch; not deployed.
- No staging SQL or E2E test has run yet.
- Production Auth leaked-password setting unchanged.
- PR #8 remains draft. No merge, production migration, production Edge Function deploy, or production config change.
- Separate Master Chat approval remains mandatory before production rollout or PR merge.
