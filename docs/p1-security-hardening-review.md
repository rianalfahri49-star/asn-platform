# P1 Security Hardening — Follow-up Review

**Status:** P1 IN PROGRESS. PR #8 remains draft and unmerged.
**Branch:** `feature/p1-security-hardening`, based on PR #4 branch `feature/admin-console-integration`.
**Production safety:** no SQL, migration, Edge Function deployment, or secret/config change was made in production. All staging changes below are isolated to `suksescpns-staging`.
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

## 6. Staging environment, effective privilege evidence, and E2E status

A separate Supabase project exists and is active:
- Project: `suksescpns-staging`
- Ref: `dnlrktjcgkpowzbmntss`
- Region: Singapore (`ap-southeast-1`)
- Production keys, secrets, and data were not copied.

### Applied staging migrations

The 16 active branch migrations and three earlier forward-only staging migrations were applied before this request. The additional migration below was created and applied only to staging:

- `20261204120000_staging_effective_privilege_cleanup.sql`
- Git commit adding migration: `d3c0f5a5956c2871142a5bb40c1ae2f31c5e89ed`

It revokes client `TRUNCATE`, table/column `REFERENCES`, and `TRIGGER` privileges across all seven application tables; removes `DELETE` on profiles; and removes table-level plus independent column-level `SELECT` from anon on `exam_attempts`. It preserves authenticated profile INSERT/UPDATE and authenticated own-attempt SELECT. The migration contains effective-privilege assertions using `has_table_privilege` and `has_column_privilege`; the migration applied successfully, so its assertions passed.

### Effective privilege results — before and after

Before migration (read-only audit):
- `authenticated` had `TRUNCATE`, `REFERENCES`, and `TRIGGER` on `questions`, `learning_materials`, and `profiles`.
- `authenticated` had `DELETE` on `profiles`.
- `anon` had table-level SELECT on `exam_attempts` and independent column SELECT grants including `answers`.
- Other authenticated column-level REFERENCES grants existed across the seven tables.

After migration (fresh effective-privilege query):

| Effective privilege | anon | authenticated |
|---|---:|---:|
| TRUNCATE on each of seven app tables | false | false |
| REFERENCES on each of seven app tables | false | false |
| TRIGGER on each of seven app tables | false | false |
| SELECT on `exam_attempts` table | false | true |
| SELECT on every `exam_attempts` column | false | preserved for authenticated owner/admin RLS |
| DELETE on `profiles` | false | false |
| INSERT on `profiles` | false | true |
| UPDATE on `profiles` | false | true |

Additional column audit: `information_schema.column_privileges` reports zero client REFERENCES column grants for all seven tables and zero anon SELECT column grants on `exam_attempts`. The authenticated SELECT on attempts remains subject to existing owner/admin RLS; direct INSERT/UPDATE/DELETE remains revoked.

Assertion output from the post-migration effective privilege query:

| Assertion | Actual | Expected | Result |
|---|---:|---:|---|
| anon table SELECT on exam_attempts | false | false | PASS |
| anon SELECT on exam_attempts.answers | false | false | PASS |
| authenticated DELETE on profiles | false | false | PASS |
| authenticated INSERT on profiles | true | true | PASS |
| authenticated UPDATE on profiles | true | true | PASS |
| authenticated TRUNCATE on questions | false | false | PASS |
| authenticated TRUNCATE on learning_materials | false | false | PASS |
| authenticated TRUNCATE on profiles | false | false | PASS |

The migration also asserts all seven tables have no client TRUNCATE, table REFERENCES, or TRIGGER privileges and no client column REFERENCES privileges. Any violation raises an exception and aborts the migration.

### Security Advisor — staging, 4 December 2026

Fresh staging Security Advisor output after the migration:
- INFO: `admin_email_otp_challenges` and `admin_verified_sessions` have RLS enabled without policies. This is intentional: both tables are inaccessible to anon/authenticated and service_role-only.
- WARN: `get_leaderboard()` is SECURITY DEFINER and callable by anon/authenticated. This is an intentional public endpoint limited to profiles with `show_on_leaderboard=true`.
- WARN: authenticated SECURITY DEFINER RPCs: `admin_list_students`, `get_admin_questions`, `get_exam_review`, `get_leaderboard`, and `submit_exam_attempt`. These are intentional client RPCs; admin RPCs require verified OTP, participant RPCs enforce ownership, and leaderboard is opt-in.
- No remaining missing EXECUTE revoke or mutable search_path finding was returned.
- Performance Advisor warnings remain tracked separately (RLS initplan / multiple permissive policies).

### Edge Function staging status and secrets blocker

- `admin-email-otp` is deployed to staging and reports `ACTIVE`, version 1, with JWT verification enabled.
- Function ID: `ac1c4f24-8d8f-4ecf-8149-f17a3410fd4d`.
- No Edge Functions were registered before deployment; the staging list now shows this function.
- Required custom secrets are **not configured/verified**: `RESEND_API_KEY`, `OTP_FROM_EMAIL`, and `OTP_PEPPER`.
- The available Supabase management actions in this session do not expose secret-setting capability. Configure these directly in the staging project's Edge Function secrets settings using a staging-only Resend API key, a verified staging sender/domain, and a newly generated staging-only pepper. Never paste these values into chat or copy production secrets.
- Until configured, the function's send action returns a sender/configuration error. OTP E2E is blocked and is not claimed as passing.

### E2E test matrix — not yet run

No synthetic Auth identities or end-to-end HTTP invocation capability were available in this execution session. Therefore none of the following is reported as passed:

1. anon participant access boundaries;
2. authenticated participant own-profile and own-attempt row isolation;
3. candidate submit CAT and review CAT through the app/API;
4. admin role without OTP denied on student directory, question-key RPC, admin SELECT/CRUD;
5. wrong/missing/invalid OTP session denied;
6. valid OTP permits admin operations and non-admin remains denied;
7. wrong, expired, replayed, concurrent, and max-attempt OTP cases;
8. expired verified session denied across admin RPC/RLS;
9. logout revokes server verified session before Auth sign-out and old access token cannot reuse it;
10. admin CRUD for questions/materials and transaction allowlist read;
11. Website Admin and APK Admin share the same Edge Function/session enforcement.

The privilege migration and SQL assertions are verified. They are not substitutes for these application-level E2E tests.

## 7. Current execution and rollout boundaries

- PR #8 remains **DRAFT and unmerged**. Master Chat approval is still required before merge or production rollout.
- Four forward-only staging hardening migrations are now present in the PR branch; the fourth is `20261204120000_staging_effective_privilege_cleanup.sql`.
- That fourth migration was applied only to staging; its effective privilege assertions passed.
- The new migration file commit is `d3c0f5a5956c2871142a5bb40c1ae2f31c5e89ed`.
- Staging Edge Function `admin-email-otp` is ACTIVE with JWT verification enabled; custom staging sender/pepper secrets remain unconfigured, so OTP E2E is blocked.
- Staging Security Advisor output and before/after privilege evidence are recorded in section 6.
- Full E2E matrix has not been run; no pass is claimed for OTP, logout/revocation, candidate CAT, admin CRUD, or transaction UI/API tests.
- No production SQL, migration, Edge Function, secret, or config was changed.
- PR #8 must remain draft until secrets are configured, synthetic identity E2E passes, and Master Chat completes the requested re-audit.


## 8. Revalidasi auditor — 5 Desember 2026

### Payment order column allowlist — fresh read-only SQL

Read-only query dijalankan pada staging dnlrktjcgkpowzbmntss terhadap seluruh kolom payment_orders. Hasilnya:

| Kolom | anon SELECT | authenticated SELECT | Expected | Result |
|---|---:|---:|---|---|
| id | false | true | allow | PASS |
| user_id | false | true | allow | PASS |
| order_id | false | true | allow | PASS |
| package_id | false | true | allow | PASS |
| amount | false | true | allow | PASS |
| status | false | true | allow | PASS |
| created_at | false | true | allow | PASS |
| paid_at | false | true | allow | PASS |
| payment_url | false | false | deny | PASS |
| provider_payload | false | false | deny | PASS |

Fresh assertion: all 10 columns matched the intended allowlist; anon has no SELECT on any payment-order column. This proves column privilege boundaries only, not candidate row isolation or UI/API E2E.

### Current Advisor results

Fresh Security Advisor check completed on 5 Dec:
- WARN (1): anon can execute public.get_leaderboard(), the documented public opt-in leaderboard exception.
- WARN (5): authenticated can execute admin_list_students, get_admin_questions, get_exam_review, get_leaderboard, and submit_exam_attempt. Keep these warnings open until negative authorization/ownership tests provide evidence for each RPC; do not revoke grants blindly because these are current client RPCs.
- INFO (2): admin_email_otp_challenges and admin_verified_sessions have RLS enabled without client policies. Intentional service-role-only tables.
- Security check status: complete.

Fresh Performance Advisor check completed on 5 Dec:
- WARN (7) auth_rls_initplan: policies on exam_attempts, learning_materials, payment_orders, profiles, questions, and user_subscriptions should be reviewed for wrapping auth function calls in scalar SELECTs.
- WARN (6) multiple_permissive_policies: authenticated SELECT policies overlap on exam_attempts, learning_materials, payment_orders, profiles, questions, and user_subscriptions.
- INFO (6) unused_index: OTP lookup, exam attempts, payment orders, questions, study activity, and subscriptions indexes currently report no usage.
- Performance check status: complete. These are performance follow-ups, not proof of authorization failure. Do not change RLS policy semantics without Master Chat review.

Fresh Health Advisor check completed on 5 Dec: no findings; check status complete.

### Logout/revocation source reconciliation

- PR #4 head at audit: 78b22442ef54aabab3e5e4fd5e6036ed437246d8. Its Edge Function source and admin UI do not yet include the shared server-side logout/revocation helper.
- PR #8 head at audit: 8997cfcd23bca8c57de3ade1ef9a495f08a4dd7d. It contains action logout in admin-email-otp, app/admin/admin-session.ts which requires successful server revocation before Auth sign-out, and Website Admin route integration. APK Admin AdminAuthService.signOut() calls the same action before Auth sign-out.
- The currently deployed staging Edge Function source also contains the logout action.
- This is source-level verification only. No logout/replay/old-token E2E has passed. After Stage A passes, Master Chat must consolidate the PR #8 logout changes into PR #4 as the sole integration path; do not merge PR #8.

### Current blockers and test status

- The available Supabase connection in this session has no secret-create/set action and no Auth synthetic-user management or Edge Function HTTP invocation action. Secrets cannot be configured by this session. The last recorded status was that RESEND_API_KEY, OTP_FROM_EMAIL, and OTP_PEPPER were not configured; current secret presence cannot be independently re-read here.
- No OTP email, valid/wrong/expired/replay, cooldown/rate-limit, verified-session expiry, logout/revocation, old-token, admin-without/with-OTP, candidate isolation, CAT submit/review, admin CRUD, or payment row-isolation E2E is claimed as passed.
- Payment-order column allowlist SQL assertions passed as shown above.
- No production operation was performed. PR #8 remains OPEN, DRAFT, NOT MERGED.


## 9. Snapshot RLS staging + static review PR #4 — 5 Desember 2026

### RLS policy inventory (read-only)

Read-only query terhadap pg_policies pada staging menunjukkan:
- profiles: peserta hanya dapat SELECT/UPDATE profil sendiri dan INSERT dengan id=auth.uid(); admin SELECT semua profil mensyaratkan app_metadata.role=admin dan private.is_admin_email_otp_verified().
- exam_attempts: peserta INSERT attempt sendiri dan SELECT attempt sendiri; admin SELECT semua attempt mensyaratkan role admin dan verified OTP.
- questions: peserta hanya melihat soal published/free atau premium dengan subscription aktif; admin ALL policy mensyaratkan role admin dan verified OTP.
- learning_materials: peserta hanya melihat materi published/free atau premium dengan subscription aktif; admin ALL policy mensyaratkan role admin dan verified OTP.
- payment_orders: peserta SELECT order sendiri; admin SELECT semua order mensyaratkan role admin dan verified OTP.
- user_subscriptions: peserta SELECT subscription sendiri; admin SELECT semua mensyaratkan role admin dan verified OTP.
- user_study_activity: hanya SELECT aktivitas sendiri untuk authenticated; tidak ada policy admin lintas-peserta.
- OTP tables tidak memiliki client policies, konsisten dengan model service-role-only.

Interpretation: policy definitions terlihat konsisten dengan pemisahan owner/admin pada staging. Ini adalah inspeksi definisi RLS, bukan uji identitas sintetis; jangan menandai row isolation atau admin CRUD E2E sebagai PASS tanpa request memakai akun terpisah.

### Static review PR #4 head 78b22442ef54aabab3e5e4fd5e6036ed437246d8

Findings from current PR #4 source:
1. app/admin/soal/page.tsx loads questions using get_admin_questions RPC, but CRUD insert/update/delete are direct table operations. They rely on questions RLS admin ALL policy and must be verified with admin OTP and negative non-admin requests.
2. app/admin/admin-auth-gate.tsx signs out directly when a non-admin logs in, and its "use another account" path also calls Supabase Auth signOut directly. The current PR #4 source does not use the shared server-side revocation helper.
3. apps/admin_mobile/lib/features/auth/admin_auth_service.dart signOut() calls only Supabase Auth signOut. It does not invoke admin-email-otp action logout in this PR #4 head.
4. apps/admin_mobile/lib/features/content/content_screen.dart directly SELECTs correct_answer and explanation from questions and directly writes questions/materials. Those operations depend on server RLS/column privileges. Admin OTP E2E is required before acceptance.
5. PR #4 branch metadata at the time of review: OPEN, DRAFT, NOT MERGED, mergeable=true. PR #4 head remains 78b22442ef54aabab3e5e4fd5e6036ed437246d8. PR #8 remains separate and draft.

Required next action after Stage A passes: consolidate the server-side logout/revocation helper and all route/mobile callers from PR #8 into PR #4, then re-run CI and web/mobile negative access tests. Do not merge PR #8, and do not change schema/auth/OTP contracts without Master Chat approval.


### PR #4 branch freshness — fresh GitHub compare, 5 Dec 2026

A fresh compare of main...feature/admin-console-integration reports:
- status: diverged
- PR #4 branch ahead of main: 21 commits
- PR #4 branch behind main: 12 commits
- compare base/main SHA and head branch were resolved by GitHub at query time.
This supersedes the earlier 2-commit-behind note in the Issue #6 body and the "one commit behind" note in the PR #4 body. Do not rebase, merge main, force-push, or synchronize automatically while Stage A is blocked. Master Chat must approve a conflict-resolution plan; then CI and integration tests must be rerun on the synchronized head.


## 10. Revalidasi tambahan — 5 Desember 2026, 23:16 WIB

### Project dan Edge Function
- Project staging `dnlrktjcgkpowzbmntss` diperiksa ulang: `ACTIVE_HEALTHY`, PostgreSQL 17.12.
- `admin-email-otp`: `ACTIVE`, version 1, `verify_jwt=true`; function id `ac1c4f24-8d8f-4ecf-8149-f17a3410fd4d`.
- Source deployment staging memuat action `send`, `verify`, `status`, dan `logout`. Parameter source: challenge 5 menit, maksimal 5 percobaan, cooldown 60 detik, rate cap 5 permintaan/15 menit, verified session 8 jam.
- Ini adalah verifikasi konfigurasi dan source; bukan bukti email provider, OTP, expiry, replay, logout, atau session revocation bekerja melalui HTTP E2E.
- Tidak ada action Supabase yang tersedia pada sesi ini untuk membuat/mengubah Edge Function secrets. Tidak ada browser profile yang tercatat telah login ke Supabase Dashboard. Karena nilai secret harus dibuat/disimpan oleh pemilik akun secara langsung, ketiga secret tidak disentuh oleh sesi ini dan status aktualnya tidak dapat dibaca kembali. Status terakhir yang terdokumentasi tetap belum terkonfirmasi: `RESEND_API_KEY`, `OTP_FROM_EMAIL`, `OTP_PEPPER`.

### SECURITY DEFINER — inspeksi katalog staging terbaru
Read-only query ke `pg_proc`, ACL efektif, dan `pg_get_functiondef` mengonfirmasi:
- Semua application-owned SECURITY DEFINER yang diperiksa memiliki `search_path = ''`.
- `admin_list_students(text,integer,integer)`: EXECUTE untuk authenticated; body mewajibkan `auth.jwt().app_metadata.role = admin` dan `private.is_admin_email_otp_verified()`.
- `get_admin_questions()`: EXECUTE untuk authenticated; body mewajibkan role admin dan verified OTP sebelum mengembalikan answer key/explanation.
- `get_exam_review(uuid)`: EXECUTE untuk authenticated; mewajibkan `auth.uid()` dan hanya mengambil attempt dengan `user_id = auth.uid()`; attempt lain menghasilkan not-found.
- `submit_exam_attempt(text,text,jsonb,integer)`: EXECUTE untuk authenticated; mewajibkan `auth.uid()`, memvalidasi payload, ID unik, durasi, dan soal published/free; attempt dibuat atas identitas `auth.uid()`. Ini RPC peserta, bukan operasi admin, sehingga tidak mensyaratkan admin OTP.
- `get_leaderboard()`: EXECUTE untuk anon dan authenticated; hanya mengagregasi profil yang memilih `show_on_leaderboard=true`. Tetap menjadi warning publik yang disengaja dan harus diterima secara eksplisit oleh auditor.
- `apply_payment_notification(text,text,jsonb)`: tidak dapat dieksekusi anon/authenticated; hanya service_role. Webhook pemanggil tetap harus memverifikasi signature provider.
- `handle_new_user()` dan `record_exam_daily_activity()`: trigger functions; tidak memiliki EXECUTE client.
- Tidak ada grant atau perubahan function dilakukan dalam pemeriksaan ini.

### RLS staging — inspeksi katalog terbaru
- RLS aktif pada delapan tabel public yang diperiksa, termasuk dua tabel OTP.
- `profiles`: own-row SELECT/INSERT/UPDATE; admin cross-row SELECT mensyaratkan role admin dan verified OTP.
- `exam_attempts`: own-row SELECT/INSERT; admin cross-row SELECT mensyaratkan role admin dan verified OTP.
- `questions` dan `learning_materials`: peserta hanya dapat membaca konten published/free atau premium dengan subscription aktif; admin ALL mensyaratkan role admin dan verified OTP.
- `payment_orders` dan `user_subscriptions`: peserta hanya dapat membaca row sendiri; admin SELECT mensyaratkan role admin dan verified OTP.
- `user_study_activity`: peserta hanya dapat membaca aktivitas sendiri; tidak ada akses lintas-peserta untuk admin.
- `admin_email_otp_challenges` dan `admin_verified_sessions`: RLS aktif tanpa policy client.
- Definisi policy konsisten dengan ownership/admin boundary yang dimaksud. Ini inspeksi policy, bukan bukti runtime dengan JWT dua peserta/admin.

### Status eksekusi dan acceptance
- SQL katalog/ACL/RLS adalah pemeriksaan read-only; tidak mengubah schema, grants, policy, secrets, atau Edge Function.
- Payment column allowlist 10/10 assertion tetap PASS sesuai section 8. `payment_url` dan `provider_payload` tidak dapat dibaca anon/authenticated menurut column privilege.
- OTP valid/salah/kedaluwarsa/replay, cooldown/rate limit, session expiry, logout/revocation, old token, admin tanpa/dengan OTP, candidate isolation, CAT lifecycle, admin CRUD, dan payment row-isolation tetap **NOT RUN** karena tidak tersedia synthetic Auth identities, HTTP invoke facility, maupun akses Dashboard yang sudah login pada sesi ini.
- Tidak ada skenario E2E yang diberi label PASS. P1 tetap **BLOCKED / NOT ACCEPTED** sampai secrets staging dikonfigurasi langsung oleh pemilik project dan seluruh skenario dijalankan dengan identitas sintetis terpisah.
- Tidak ada operasi production, tidak ada perubahan kontrak backend, dan PR #8 tetap DRAFT/OPEN/NOT MERGED.


## 11. Tahap 2 — production privilege remediation candidate (5 Desember 2026)

### Scope dan provenance

Audit read-only dilakukan pada production `xrkrzzfcyobrcauxtzaj` dan staging `dnlrktjcgkpowzbmntss`. Tidak ada SQL/migration/secret/config yang diterapkan ke production.

Riwayat migration production menunjukkan:
- `20261117163339 platform_core` secara eksplisit memberi `SELECT` pada seluruh `payment_orders` kepada `authenticated`. Karena `payment_url` dan `provider_payload` merupakan kolom tabel tersebut, keduanya ikut mendapat akses SELECT.
- Migration awal `platform_core` memberi grant terbatas untuk `profiles`, `exam_attempts`, dan `payment_orders`; grant ekstra pada objek yang dibuat role postgres juga berasal dari default privileges schema `public`.
- Katalog `pg_default_acl` production menunjukkan default ACL tabel di schema `public` untuk role pembuat `postgres` memberikan `arwdDxtm` kepada `anon` dan `authenticated` (seluruh privilege tabel). Ini menjelaskan grant tambahan seperti anon SELECT attempts, authenticated DELETE profiles, dan authenticated TRUNCATE questions. Default ACL sistemik ini belum diubah oleh kandidat migration ini dan perlu keputusan terpisah karena berdampak pada semua tabel public baru.
- ACL tabel production juga menunjukkan grant luas pada `learning_materials` dan `user_subscriptions`. Keduanya di luar lima target tahap ini dan perlu audit/approval scope lanjutan; tidak ada policy yang dihapus massal.

### Temuan tambahan yang terdeteksi

Selain lima privilege yang diminta, production saat ini juga memberi `anon` table-level SELECT pada `payment_orders`. Kandidat migration menutup akses anon tersebut sekaligus seluruh SELECT column-level anon pada tabel pembayaran.

### Dampak aplikasi dan kontrak yang dipertahankan

- Website User dan APK User: authenticated SELECT atas attempt sendiri tetap tersedia di bawah RLS; penulisan attempt tetap melalui RPC `submit_exam_attempt()`. Tidak ada perubahan RPC, signature, atau payload.
- Website Admin dan APK Admin: authenticated SELECT attempt tetap tersedia; grant INSERT/UPDATE/DELETE pada questions tetap ada untuk jalur CRUD admin yang dibatasi RLS. Profile self-service SELECT/INSERT/UPDATE tetap tersedia; client DELETE profile tidak didukung.
- Website Admin transaction view: source `app/admin/data-view.tsx` mengambil tepat delapan kolom `id,user_id,order_id,package_id,amount,status,created_at,paid_at`. Tidak memakai `SELECT *`. Payment write tetap server-side.
- Payment column allowlist tidak memberi akses ke `payment_url` atau `provider_payload` untuk anon/authenticated.
- Migration tidak mengubah RLS, policy, RPC, function, Auth, atau API contract.

**OTP dependency:** policy admin production yang diperiksa masih role-only dan belum memanggil `private.is_admin_email_otp_verified()`. OTP migration dan policy OTP-gated tersedia di staging, tetapi belum tercatat di production. Karena itu, migration privilege ini tidak boleh dianggap sebagai pemenuhan OTP production. Deployment OTP production adalah workstream/dependency terpisah yang perlu disetujui dan diuji; tidak disisipkan diam-diam ke migration grant ini.

### Candidate migration dan regression script

- Migration: `supabase/migrations/20261205162420_candidate_production_privilege_remediation.sql`
- Regression script: `supabase/sql/production_privilege_remediation_regression.sql`
- Migration DB version applied on staging: `20261205162420`, name `candidate_production_privilege_remediation`.
- Migration is forward-only and contains effective-privilege assertions. It revokes anon table/column SELECT on attempts, client DELETE on profiles, client TRUNCATE on questions, and table/column SELECT on payment_orders before regranting exactly eight payment columns to authenticated.

### Staging validation — 5 December 2026

Candidate migration applied successfully to staging only. Post-migration read-only query returned:

| Assertion | Actual | Expected | Result |
|---|---:|---:|---|
| anon SELECT exam_attempts | false | false | PASS |
| authenticated DELETE profiles | false | false | PASS |
| authenticated TRUNCATE questions | false | false | PASS |
| anon/authenticated table SELECT payment_orders | false / false | false / false | PASS |
| authenticated SELECT payment_orders.provider_payload | false | false | PASS |
| authenticated SELECT payment_orders.payment_url | false | false | PASS |
| authenticated SELECT each of eight allowlisted payment columns | true | true | PASS |
| anon SELECT every payment_orders column | false | false | PASS |
| authenticated profiles SELECT/INSERT/UPDATE | true | true | PASS |
| authenticated exam_attempts SELECT | true | true | PASS |
| authenticated questions INSERT/UPDATE/DELETE | true | true | PASS |

The SQL migration's internal assertions completed without exception. The separately queried effective privileges matched all 16 regression assertions. The corresponding production query still showed the five original privileges as true; production was read-only and unchanged.

Staging policy inventory also confirms the relevant admin policies for questions, profiles, exam_attempts, and payment_orders require both trusted `app_metadata.role=admin` and `private.is_admin_email_otp_verified()`. This is policy-definition evidence only, not live admin OTP E2E.

### Rollback / recovery plan

This is a security-tightening forward-only migration. Do not reverse it by restoring broad grants. If an application regression occurs:
1. pause the affected release/client rollout and retain the migration and SQL assertion output;
2. diagnose the exact failing query/column and verify whether it is an approved contract dependency;
3. if a new read is legitimately required, propose a narrowly scoped column grant plus matching RLS review and regression tests; do not restore table-level SELECT;
4. if a migration defect is confirmed, prepare a separately reviewed corrective forward migration. Do not run ad-hoc GRANTs in production;
5. production deployment remains blocked until Master Chat gives explicit approval and the OTP production dependency is resolved.

Data backup/restore is not needed for these GRANT/REVOKE-only statements because they do not modify rows. Recovery is privilege reapplication through a separately approved corrective migration, not database restore.

### Remaining risks and gate

- P1 remains BLOCKED overall because Stage 1 OTP, identity-isolation, CAT, logout/revocation, and admin CRUD E2E have not passed.
- Production admin RLS is currently role-only; OTP enforcement must be planned and accepted separately before production admin workflows can be represented as OTP-secured.
- Broad `postgres` default privileges for future `public` tables remain. A separate default-privilege hardening plan must inventory all current public tables and migration grants before changing this global default.
- Existing broad ACLs on `learning_materials` and `user_subscriptions` need a separately scoped privilege review.
- No production operation was performed. PR #8 remains draft and unmerged.


## 11. Tahap 1A — audit dependency secrets OTP staging (5 Desember 2026)

### Identitas target
- Project: `suksescpns-staging`
- Ref: `dnlrktjcgkpowzbmntss`
- Region: `ap-southeast-1`
- Project status: `ACTIVE_HEALTHY`
- Edge Function: `admin-email-otp`
- Function ID: `ac1c4f24-8d8f-4ecf-8149-f17a3410fd4d`
- Function status/version: `ACTIVE` / v1
- `verify_jwt=true`
- Deployed source checksum: `34bbe4f2ac336b83370204d71f578335a3757f1a346a54460141a17b42d589e0`

### Source-level environment dependency
Audit langsung terhadap source deployment staging `index.ts`:
- `RESEND_API_KEY`: dibaca di `sendEmail()`, dipakai sebagai Bearer credential ke Resend API.
- `OTP_FROM_EMAIL`: dibaca di `sendEmail()`, dipakai sebagai field `from` pada payload email.
- `OTP_PEPPER`: dibaca pada awal request dan wajib tersedia; digunakan sebagai input hash SHA-256 bersama user ID, session ID, dan OTP.
- Platform-provided dependencies yang juga wajib: `SUPABASE_URL`, `SUPABASE_ANON_KEY` (fallback `SUPABASE_PUBLISHABLE_KEY`), dan `SUPABASE_SERVICE_ROLE_KEY`. Ini dikelola platform, bukan tiga secret manual.
- Missing SUPABASE vars atau `OTP_PEPPER` menghasilkan HTTP 503 "Server authentication is not configured".
- Missing `RESEND_API_KEY` atau `OTP_FROM_EMAIL` menghasilkan HTTP 503 "Email sender is not configured" pada aksi send.

### Checklist manual secrets
| Secret name | Source requirement | Status audit |
|---|---|---|
| `RESEND_API_KEY` | API key dedicated STAGING dari Resend, akses pada sender/domain staging terverifikasi | NOT VERIFIED |
| `OTP_FROM_EMAIL` | Sender address pada domain terverifikasi di Resend; khusus STAGING | NOT VERIFIED |
| `OTP_PEPPER` | Random secret baru khusus STAGING, minimal 32 random bytes; jangan reuse antar environment | NOT VERIFIED |

No secret value was requested, displayed, logged, stored in GitHub, or changed by this audit. Toolset saat ini tidak menyediakan operasi Supabase Edge Function secret-management/list, dan tidak ada browser session Dashboard Supabase yang sudah terautentikasi. Keberadaan secret berstatus **UNKNOWN / NOT VERIFIED**, bukan dinyatakan ada atau tidak ada.

### Panduan konfigurasi oleh pemilik project
1. Login ke Supabase Dashboard dan pilih project `suksescpns-staging`; pastikan ref `dnlrktjcgkpowzbmntss` pada URL project.
2. Buka Edge Functions → Secrets.
3. Tambahkan tiga nama secret di atas dengan nilai STAGING-only, lalu Save.
4. Generate `OTP_PEPPER` secara lokal dengan cryptographic random generator, misalnya `openssl rand -hex 32`. Jangan kirim output ke chat, issue, log, atau repository. Simpan pada secret manager yang disetujui.
5. Gunakan Resend API key khusus staging dan sender identity staging yang sudah diverifikasi. Jangan salin key atau sender production.
6. Periksa daftar secret berdasarkan nama saja; jangan reveal/copy nilai.

### Redeploy/restart
Dokumentasi resmi Supabase menyatakan secret yang baru disimpan langsung tersedia untuk Edge Functions yang sudah deploy; redeploy tidak diperlukan. Source/version fungsi tidak perlu berubah hanya untuk menambahkan environment values. Jangan redeploy hanya untuk memuat secrets. Jika runtime tetap melaporkan konfigurasi hilang, periksa project yang dipilih, nama secret, dan log fungsi sebelum mempertimbangkan deployment kode.

### Bukti runtime yang diperlukan untuk menutup Tahap 1A
- Daftar Dashboard menampilkan ketiga nama secret pada project staging (bukti nama saja).
- Jalankan alur OTP send menggunakan identitas admin staging. HTTP success dan email diterima dari sender staging membuktikan konfigurasi Resend diterima dan handler melewati pemeriksaan environment, termasuk `OTP_PEPPER`.
- Verifikasi OTP yang diterima satu kali pada session staging yang sama. Keberhasilan ini membuktikan pepper yang sama dibaca konsisten untuk hash dan verifikasi.
- Jangan gunakan action `status` saja sebagai bukti: source menunjukkan `status` tidak membaca variabel sender Resend.
- Catat timestamp, project ref, function version, HTTP status/result yang sudah disensor, dan observasi email saja. Jangan catat OTP atau nilai secret.

### Status Tahap 1A
**BLOCKED / NOT COMPLETE.** Source deployment dan nama environment variable telah diverifikasi, tetapi keberadaan secret tidak dapat dibaca melalui tool yang tersedia dan tidak ada Dashboard terautentikasi atau pemanggilan OTP runtime yang dilakukan. Belum ada bukti runtime secret-read. Tidak ada redeploy. Tidak ada resource production, schema, kontrak API, atau deployed function yang diubah.


## 12. Re-audit Master Chat — 7 Desember 2026

### Baseline and source governance
- Master Skill source ditemukan pada branch `docs/master-skill-central-instructions`, file `docs/project-governance/MASTER-SKILL-SUKSES-CPNS.md`; file ini belum ditemukan pada tree `main` yang diperiksa.
- Coordination Plan berada pada `main`: `docs/project-governance/MASTER-COORDINATION-PLAN.md`.
- GitHub Issue #6 tetap backlog koordinasi resmi.
- `main` terbaru saat audit: `75244020ddb50ad453dc255b5fecea32e20ba739`.
- PR #4: OPEN / DRAFT / NOT MERGED; head `78b22442ef54aabab3e5e4fd5e6036ed437246d8`; 21 ahead / 13 behind main; merge base lama `b58d148a05454a20fc029c256e8694a707001319`.
- PR #8: OPEN / DRAFT / NOT MERGED; base tetap PR #4; head sebelum addendum ini `10a190cc1026a7631758a75229f5f9ce0404a9bf`; tidak dilakukan retarget/rebase/force-push.

### Migration reconciliation
- Production Supabase history berisi 19 records, termasuk version `20261205181758`, name `production_privilege_remediation_20261206`.
- Pencarian file/commit pada `main` dan branch PR #8 tidak menemukan SQL source untuk version tersebut. Tidak ada source SQL yang dapat diverifikasi/checksum untuk rekonsiliasi.
- **Migration tersebut tidak diulang, tidak diubah, dan tidak dibuat ulang.** Perlakukan sebagai remote-applied / source-unreconciled sampai pemilik menemukan file SQL asli atau artefak eksekusi yang otoritatif.
- Staging history setelah addendum ini berisi 22 records; versi remote untuk default privilege migration adalah `20261206231811`, name `candidate_public_default_privilege_hardening`. Filename repository diselaraskan ke versi remote tersebut.

### Effective privilege / RLS audit — focused tables
Read-only catalog audit dilakukan pada `learning_materials`, `questions`, `profiles`, `exam_attempts`, `payment_orders`, dan `user_subscriptions` di STAGING dan PRODUCTION.

**STAGING (ref `dnlrktjcgkpowzbmntss`):**
- RLS enabled pada keenam tabel; owner `postgres`; FORCE RLS tidak aktif.
- Tidak ada anon table SELECT pada `exam_attempts`, `profiles`, `questions`, `payment_orders`, atau `user_subscriptions`.
- `learning_materials`: anon SELECT tetap ada untuk policy materi gratis terbit; authenticated table CRUD tetap ada untuk admin, dibatasi RLS dan OTP.
- `profiles`: authenticated SELECT/INSERT/UPDATE tetap ada untuk self-service dan admin read; DELETE tidak ada.
- `questions`: authenticated INSERT/UPDATE/DELETE tetap ada; table-level SELECT tidak ada. Kolom `correct_answer`, `explanation`, dan `option_scores` tidak dapat dibaca anon/authenticated.
- `exam_attempts`: authenticated SELECT tetap ada dengan RLS owner/admin; anon SELECT dan client write/TRUNCATE/REFERENCES/TRIGGER tidak ada.
- `payment_orders`: table-level SELECT tidak ada; authenticated SELECT hanya pada delapan kolom allowlist `id,user_id,order_id,package_id,amount,status,created_at,paid_at`; `payment_url` dan `provider_payload` tidak dapat dibaca anon/authenticated.
- `user_subscriptions`: authenticated SELECT ada, dibatasi policy owner/admin OTP; anon SELECT tidak ada.
- Admin policies yang diperiksa memeriksa `app_metadata.role=admin` dan `private.is_admin_email_otp_verified()`.

**PRODUCTION (ref `xrkrzzfcyobrcauxtzaj`):**
- RLS enabled pada keenam tabel; owner `postgres`; FORCE RLS tidak aktif.
- Lima assertion terdahulu kini terbaca false: anon table SELECT `exam_attempts`; authenticated DELETE `profiles`; authenticated TRUNCATE `questions`; client SELECT `payment_url`; client SELECT `provider_payload`.
- Payment table-level SELECT tidak ada; authenticated dapat SELECT delapan kolom allowlist yang sama; dua kolom sensitif ditolak.
- Namun table-level ACL lain masih luas: anon/authenticated masih memiliki sejumlah INSERT/UPDATE/DELETE/TRIGGER/REFERENCES/TRUNCATE pada `exam_attempts`, `learning_materials`, `payment_orders`, `profiles`, `questions`, dan `user_subscriptions` (detail berbeda per tabel). RLS membatasi row access, tetapi least-privilege table ACL production belum lulus.
- Policy admin production masih hanya memeriksa `app_metadata.role=admin`, tanpa verified OTP predicate. Production belum memiliki Edge Function `admin-email-otp` dan belum memiliki tabel OTP.
- Tidak ada perubahan production dilakukan.

### Default privileges
- Sebelum addendum, STAGING dan PRODUCTION memiliki default ACL public untuk owner `postgres` yang memberikan table privileges kepada anon/authenticated dan EXECUTE function defaults kepada public/client roles.
- Default ACL juga mencatat owner `supabase_admin` untuk objek public; ini diperlakukan sebagai platform-managed dan **tidak diubah**.
- Pada STAGING saja, migration `20261206231811_candidate_public_default_privilege_hardening` membatasi default privileges untuk objek public yang dibuat role `postgres`: revoke table defaults untuk anon/authenticated dan revoke function EXECUTE defaults untuk PUBLIC/anon/authenticated. Existing object grants, RLS, function bodies, sequences, dan default ACL owner `supabase_admin` tidak disentuh.
- Staging regression assertions PASS: tidak ada client table default privileges dan public/client function default EXECUTE untuk `postgres/public`; existing profile self-service grants dan question admin CRUD grants tetap ada; sensitive answer columns tetap tidak terbaca.
- Migration ini hanya untuk STAGING; jangan salin ke PRODUCTION tanpa review/approval. Objek baru yang memerlukan akses client harus diberi explicit GRANT pada migration masing-masing.

### SECURITY DEFINER / function audit
- Lima fungsi diperiksa: `admin_list_students`, `get_admin_questions`, `get_exam_review`, `get_leaderboard`, `submit_exam_attempt`. Semuanya owner `postgres`, SECURITY DEFINER, dan EXECUTE untuk authenticated; leaderboard juga EXECUTE untuk anon.
- STAGING: kelima fungsi memakai `search_path=''`; source yang diperiksa menunjukkan pemeriksaan admin app_metadata + verified OTP untuk admin RPC, owner binding untuk exam review, dan opt-in leaderboard aggregate. Tetap wajib E2E negatif sebelum menerima EXECUTE grants.
- PRODUCTION: `admin_list_students` memakai empty search_path tetapi OTP check conditional bila tabel OTP tersedia; tabel OTP tidak ada di production. `get_admin_questions`, `get_exam_review`, `submit_exam_attempt` memakai `search_path=public, pg_temp`; leaderboard memakai `search_path=public`. Seluruhnya SECURITY DEFINER owner postgres. Ini temuan P1 yang perlu perbaikan melalui migration terkoordinasi dan uji regresi, bukan perubahan otomatis.
- Advisor warning authenticated EXECUTE tidak otomatis berarti vulnerability jika caller checks tepat; tetap harus diuji dengan akun anon, peserta, admin tanpa OTP, admin valid, dan owner/non-owner.

### Advisor snapshot
- STAGING Security/Performance/Health checks lengkap. Security warnings: anon EXECUTE pada opt-in `get_leaderboard()`; authenticated EXECUTE pada lima SECURITY DEFINER RPC; dua INFO RLS-enabled/no-policy untuk tabel OTP (service-role-only, expected). Performance: 7 auth RLS initplan warnings, 6 multiple-permissive-policy warnings, 6 unused-index INFO. Health: no findings.
- PRODUCTION checks lengkap. Security: anon EXECUTE leaderboard, authenticated EXECUTE lima SECURITY DEFINER RPC, leaked-password protection disabled. Performance: 6 multiple-permissive-policy warnings dan 3 unused-index INFO. Health: no findings.
- Policy consolidation tidak dilakukan karena butuh regression row-level dan E2E untuk memastikan OR semantics tidak berubah. Unused indexes tidak dihapus karena usage stats belum cukup untuk membuktikan tidak dipakai saat beban normal.

### Website Admin code review on PR #4
- Bank soal memuat melalui RPC `get_admin_questions()`; create/update/delete dan import CSV memakai table writes yang dibatasi RLS. Tidak ditemukan SELECT langsung kolom jawaban untuk memuat daftar soal.
- Peserta dimuat melalui RPC `admin_list_students()`.
- Analitik membaca `exam_attempts`; transaksi membaca hanya delapan kolom allowlist `payment_orders`.
- Materi menggunakan direct table CRUD dan bergantung pada RLS admin OTP.
- Dashboard membaca agregat dan aktivitas melalui Supabase client, bergantung pada RLS admin OTP.
- Route `/admin/pengguna` pada PR #4 hanya menyediakan daftar/search/pagination peserta; belum ada workflow perubahan role/status akun. Modul transaksi dan analitik bersifat read-only pada implementasi yang diperiksa.
- PR #4 logout handlers masih memanggil `auth.signOut()` langsung; helper revocation `signOutAdmin` tersedia pada PR #8, belum terkonsolidasi ke PR #4. Jangan mengklaim logout/revocation lintas client selesai sebelum helper yang sama diintegrasikan dan diuji.
- Vercel preview PR #4 yang ditemukan READY berasal dari head lama `78b22442...`; workflow GitHub `Admin Flutter APK` SUCCESS pada head yang sama. Ini bukan web build terkini atau OTP/device E2E.

### OTP / E2E gate
- STAGING Edge Function `admin-email-otp` tetap ACTIVE v1, `verify_jwt=true`; PRODUCTION tidak memiliki Edge Function.
- Keberadaan tiga custom secrets staging tetap UNKNOWN/NOT VERIFIED melalui tool yang tersedia. Status sebelumnya tercatat belum dikonfigurasi; tidak ada nilai secret dibaca/ditampilkan.
- Tidak ada runtime invoke/inbox/browser session atau synthetic Auth identities yang tersedia pada eksekusi ini. Tidak ada OTP E2E yang diklaim lulus.
- Send/email received, valid/wrong/expired/replay, cooldown, rate limit, status, session expiry, logout/revocation, old token, admin no-OTP/valid-OTP, candidate isolation, CAT submit/review, transaction row isolation, dan full CRUD E2E tetap NOT RUN/BLOCKED.

### Status dan recovery
- Migration `20261206231811` bersifat forward-only. Jika aplikasi mendatang mengalami kegagalan karena default ACL tertutup, recovery harus berupa migration baru yang memberikan GRANT eksplisit hanya kepada role/objek yang dibutuhkan setelah identifikasi; jangan mengembalikan blanket default grants. Existing ACL tidak perlu rollback karena tidak diubah.
- Risiko tersisa: production table ACL dan SECURITY DEFINER search_path/OTP gating; production migration source unreconciled; supabase_admin default ACL broad; staging custom secrets/runtime E2E; RLS performance findings; PR #4 divergence dan missing role/status CRUD.
- **P1 tetap BLOCKED / NOT COMPLETE. PR #8 tetap DRAFT / OPEN / NOT MERGED. PR #4 tetap DRAFT / OPEN / NOT MERGED. No production changes, no merge, no deploy.**


---

# Addendum Master re-audit — cross-environment snapshot 7 December 2026

## Scope and guardrails
Read-only verification against Supabase staging `dnlrktjcgkpowzbmntss` and production `xrkrzzfcyobrcauxtzaj`, GitHub `main` at `75244020ddb50ad453dc255b5fecea32e20ba739`, PR #4, PR #8, and Issue #6. No DDL, grant, policy, secret, function deployment, merge, branch retarget, or production write was performed. MASTER-SKILL-SUKSES-CPNS was not available in indexed Project/Library files or repository tree; MASTER-COORDINATION-PLAN.md was reviewed and remains the coordination baseline.

## Migration provenance
- Production remote history records version `20261205181758`, name `production_privilege_remediation_20261206`.
- That exact source SQL file was not found on `main`, PR #8 branch, or in the PR #8 changed-file inventory. GitHub code search also returned no result. Its checksum and original author/commit therefore remain unknown.
- Staging history does not contain version `20261205181758`; it contains `20261206231811 candidate_public_default_privilege_hardening`.
- **Do not replay, reconstruct, rename, or amend the production migration.** Preserve the remote history as-is until the original SQL is recovered from an authoritative backup/branch/commit or Supabase migration archive. A migration-history row alone does not prove source equivalence.

## Effective table privileges and RLS
All six target tables have RLS enabled in both environments; FORCE RLS is false.

### Production
- `exam_attempts`: anon and authenticated have broad table privileges including SELECT/INSERT/UPDATE/DELETE (RLS currently constrains rows). This is a critical least-privilege gap.
- `learning_materials` and `user_subscriptions`: anon and authenticated have broad table privileges, including writes; row policies currently constrain effective rows.
- `profiles`: anon and authenticated have broad table privileges except DELETE; self-service and admin RLS policies remain in place.
- `questions`: no table-level SELECT, but broad write grants remain; column-level SELECT grants expose only non-answer columns to anon/authenticated. Answer/explanation columns remain restricted by the column ACLs checked.
- `payment_orders`: no table-level SELECT for anon/authenticated; authenticated has SELECT on the eight-column allowlist `id,user_id,order_id,package_id,amount,status,created_at,paid_at`; `payment_url` and `provider_payload` are not included. However, anon/authenticated still have broad non-SELECT table privileges in the current ACL.
- RLS is enabled but not forced; owner/service-role paths remain privileged by design.

### Staging
- `exam_attempts`: anon SELECT denied; authenticated SELECT retained for own/admin policy paths.
- `learning_materials`: anon/authenticated SELECT exists at grant level; authenticated write grants exist. RLS includes published-free/premium subscription policies and admin policy with `private.is_admin_email_otp_verified()`.
- `questions`: table-level SELECT denied to anon/authenticated; column-level SELECT for non-answer fields exists. `correct_answer`, `explanation`, and `option_scores` are not in the client column grants. Authenticated question write grants are retained for admin CRUD and rely on OTP-gated RLS.
- `profiles`: anon SELECT denied; authenticated self-service SELECT/INSERT/UPDATE and admin SELECT remain policy-scoped; DELETE denied.
- `payment_orders`: table-level SELECT denied; eight allowlisted columns are SELECTable by authenticated; `payment_url` and `provider_payload` remain denied to client roles.
- `user_subscriptions`: authenticated SELECT grant retained and constrained by own/admin policies; anon SELECT denied.

These are effective privilege and policy metadata checks, not row-isolation E2E tests.

## Default privileges
- Production default ACLs for `postgres` and `supabase_admin` include broad table grants to anon/authenticated and EXECUTE on future functions. Future sequences are also broadly granted.
- Staging `postgres` default table grants are restricted and future function EXECUTE is limited to owner/service_role, matching candidate migration `20261206231811`; however, sequence defaults remain broad.
- Staging `supabase_admin` default ACLs remain broad for tables, sequences, and functions. The existing candidate migration intentionally did not alter this owner. Do not change system-managed `supabase_admin` defaults until ownership/provisioning impact is confirmed.
- Remaining forward-only migration candidates require Master approval because they change shared default privileges, grants, or RPC authorization semantics. Do not mass-revoke privileges or drop policies.

## SECURITY DEFINER / EXECUTE / search_path
- Both projects expose five authenticated-callable SECURITY DEFINER RPCs flagged by Security Advisor: `admin_list_students`, `get_admin_questions`, `get_exam_review`, `get_leaderboard`, and `submit_exam_attempt`. `get_leaderboard()` is also anon-callable and is currently the public opt-in leaderboard endpoint.
- Production function owners for the inspected functions are `postgres`. Production `admin_list_students` and `get_admin_questions` are not protected by a verified OTP session; `admin_list_students` conditionally checks the OTP session table only if that table exists, and production has no OTP schema/function deployed. `get_admin_questions` checks admin role only. Production also has SECURITY DEFINER functions with `search_path=public` or `public, pg_temp`, which require hardening review.
- Staging admin RLS policies for the six target tables include the verified-session predicate. OTP service tables have RLS enabled with no client policies (intentional service-role-only access).
- A staging source inspection found `get_admin_questions()` must be separately verified for OTP gating; SECURITY DEFINER bypasses table RLS, so an OTP-gated RLS policy alone is not sufficient. Do not treat this RPC as safe until the function body itself checks the verified session or an equivalent approved authorization boundary.
- SECURITY DEFINER Advisor warnings are not automatically false positives. Keep the public leaderboard only if the opt-in aggregate contract is accepted; require explicit caller/ownership/session checks for every admin-sensitive function.

## Fresh Advisor snapshot
Observed 6 Dec 2026 23:27 UTC:
- Staging Security: 1 anon SECURITY DEFINER warning (`get_leaderboard`), 5 authenticated SECURITY DEFINER warnings, 2 INFO service-role-only OTP tables.
- Production Security: same 1 anon + 5 authenticated SECURITY DEFINER warnings, plus leaked-password protection disabled.
- Staging Performance: 7 auth/RLS initplan warnings, 6 multiple-permissive-policy warnings, 6 unused-index INFO findings.
- Production Performance: 6 multiple-permissive-policy warnings, 3 unused-index INFO findings.
- Health Advisor: no findings in either environment.
- Do not collapse permissive policies or drop unused indexes without behavior/load evidence; no such changes were made.

## OTP staging state and runtime evidence
- Staging `admin-email-otp`: ACTIVE version 1, `verify_jwt=true`, checksum `34bbe4f2ac336b83370204d71f578335a3757f1a346a54460141a17b42d589e0`.
- Production has no Edge Functions registered.
- Source requires `RESEND_API_KEY`, `OTP_FROM_EMAIL`, and `OTP_PEPPER` in addition to platform Supabase environment variables. Secret-management/listing and authenticated HTTP invoke/inbox tools are not available in this execution context; custom secret presence remains UNKNOWN / NOT VERIFIED.
- No OTP E2E result is claimed. Send/email receipt, valid/wrong/expired/replay, cooldown, rate limit, status, session expiry, logout/revocation, old token, admin no-OTP/valid-OTP across RPC/CRUD all remain BLOCKED / NOT RUN.
- Supabase docs state newly saved Edge Function secrets are available to deployed functions immediately; no redeploy is required solely for adding secrets.

## Website Admin review and integration
- PR #8 changes the admin console modules and calls `get_admin_questions()` RPC for the bank-soal listing; this is preferable to direct candidate-facing SELECT of answer columns, but the RPC's SECURITY DEFINER body must be OTP-gated.
- PR #8 `data-view.tsx` reads analytics from `exam_attempts` and transactions from the eight-column `payment_orders` allowlist; actual access and CRUD remain unverified without a synthetic admin identity with OTP.
- Material CRUD uses direct table writes and depends on OTP-gated RLS. Dashboard and analytics use direct aggregate reads subject to the same policies.
- User management is read/search/paginated via `admin_list_students`; role/status mutation CRUD was not found in the reviewed scope. Analytics and transactions are read-only in the reviewed implementation. No full admin CRUD acceptance claim.
- PR #8 contains `signOutAdmin` to revoke the OTP session before Auth sign-out. PR #4 still requires consolidation and E2E verification of the same shared logout path.
- PR #4 and PR #8 remain DRAFT/OPEN/NOT MERGED. PR #8 base remains `feature/admin-console-integration`; no retarget or rebase was attempted. Current main is newer than the baseline previously recorded in PR metadata; branch sync is deferred pending Master approval.

## Test and recovery gate
- Latest observed GitHub Actions run for PR #8: Admin Flutter APK run `47715552096`, SUCCESS. This is Flutter analyze/test/release build workflow, not Next.js web build, OTP, device installation, or backend E2E.
- No synthetic identities, browser session, mail inbox, or Edge Function invoke action were available. Full Website Admin route/CRUD, row isolation, CAT, transaction, and OTP E2E are NOT RUN.
- Existing staging migrations are forward-only. If an approved change causes access regression, recover with a new, narrowly scoped forward migration restoring only required grants/policies after identifying the exact dependency; do not rewrite history or blanket-restore grants. Before any staging DDL, snapshot the relevant ACL/policy/function definitions and migration history. Production recovery is not authorized in this task.
- Status: **P1 BLOCKED / NOT COMPLETE. Website Admin NOT READY FOR ACCEPTANCE.** No production changes, no migration replay, no API/RPC changes, no branch sync, no merge, and no deployment were performed.


## Correction — exact STAGING SECURITY DEFINER body verification (7 Dec 2026)
A targeted read of `pg_get_functiondef` on both projects confirms:
- STAGING `public.get_admin_questions()` checks both `app_metadata.role = admin` and `private.is_admin_email_otp_verified()`; it uses an empty search_path and has EXECUTE for authenticated/service_role. This is the intended verified-session gate at source level.
- STAGING `public.admin_list_students()` likewise checks role and `private.is_admin_email_otp_verified()`, with empty search_path.
- PRODUCTION versions of both functions do not require OTP verification. `admin_list_students()` only checks the OTP session table conditionally if that table exists; the table does not exist in production. `get_admin_questions()` checks admin role only and retains `search_path=public, pg_temp`.
- STAGING `get_exam_review()` and `submit_exam_attempt()` are candidate-owned student flows with `auth.uid()` checks, not admin OTP endpoints; production equivalents also check user ownership/authentication but retain mutable `search_path=public, pg_temp`.
This corrects any ambiguity in the preceding paragraph: the STAGING `get_admin_questions()` function body has been verified as OTP-gated; the production function has not.


## Regression SQL executed on STAGING — 7 Dec 2026
Two existing read-only DO-block regression scripts were executed against `dnlrktjcgkpowzbmntss` after verifying the staging migration history:
- `supabase/sql/public_default_privilege_hardening_regression.sql`: PASS (no exception; empty result set). Confirms postgres/public future table grants and function EXECUTE defaults are closed, while existing profile self-service and admin question CRUD grants remain, and sensitive question columns stay unreadable.
- `supabase/sql/production_privilege_remediation_regression.sql`: PASS (no exception; empty result set). Confirms anon cannot SELECT `exam_attempts`, client profiles DELETE is denied, client questions TRUNCATE is denied, payment table-level SELECT is denied, the eight authenticated payment columns remain allowlisted, and sensitive payment columns remain denied.
Both scripts are read-only assertions; they do not alter schema or ACLs. The first script's header still names candidate version `20261207061500`, while the applied staging migration history/source is `20261206231811`; this documentation/header mismatch does not change the assertions but should be normalized in a future docs-only edit.
These SQL assertions do not substitute for synthetic-user row isolation, CAT, OTP, or HTTP/CRUD E2E.

## Execution snapshot — 7 Dec 2026, current revalidation

Repository and branch state:
- Current `main`: `75244020ddb50ad453dc255b5fecea32e20ba739`.
- PR #4 head at audit start: `1bdf2c118d7d4dce5b10521227517c8698cfe71f`, 22 ahead / 13 behind main.
- PR #8 head at audit start: `c30e2036ca5f2f63632a27b07365e39c56387e93`, 83 ahead / 13 behind main; relative to PR #4, PR #8 is 62 ahead / 1 behind.
- Documentation-only update on PR #4 was committed as `f1b5762aa3412d74381b00985022cde5ccc2bcc2`. No code, SQL, Edge Function deployment, migration, or production change was made by this audit.

Current STAGING read-only checks:
- Project `dnlrktjcgkpowzbmntss` ACTIVE_HEALTHY; migration ledger contains 22 records, including `20261206231811_candidate_public_default_privilege_hardening`.
- Edge Function `admin-email-otp` is ACTIVE v1 with `verify_jwt=true`.
- Effective column privilege assertions remain false for client reads of `questions.correct_answer`, `questions.explanation`, `payment_orders.payment_url`, and `payment_orders.provider_payload`.
- Existing public sequences: none returned by `pg_sequences`. However, postgres-created future sequence default ACL still grants `USAGE/SELECT` to anon/authenticated (`rwU`); this is a residual default-ACL surface and requires a narrowly scoped candidate plus regression evidence before any change.
- Post-hardening postgres-created future table defaults no longer grant client DML; postgres-created future function EXECUTE defaults are restricted to postgres/service_role. The sequence default ACL is distinct and was not closed by the current candidate.
- Platform-managed `supabase_admin` defaults remain broad. Do not alter them without vendor guidance and evidence that application objects are created under that owner.
- Existing explicit `MAINTAIN` grants remain on several current public tables: anon on `exam_attempts`, `learning_materials`, `payment_orders`, `questions`, and `user_subscriptions`; authenticated on those plus `profiles`. `user_study_activity` has no such client grant. These are maintenance privileges, not row SELECT, but remain outside least-privilege review and must not be removed without a contract/ownership impact assessment.
- The current staging RLS inventory still contains multiple permissive participant/admin policies on questions, materials, profiles, attempts, payment orders, and subscriptions. Preserve semantics; do not drop policies without route/CAT regression evidence.

Current code integration findings:
- PR #8 already provides the single intended logout implementation: `app/admin/admin-session.ts` calls Edge Function `action=logout`, checks successful server revocation, and only then calls Supabase Auth signOut. Its Edge Function revokes outstanding challenges and deletes the verified-session row. APK Admin's `AdminAuthService.signOut()` follows the same order.
- PR #4's branch source still has direct Auth signOut paths and its Edge Function version lacks the logout action. Consolidate PR #8's existing implementation into PR #4; do not duplicate or independently redesign it.
- PR #4 admin pages use client-side Supabase clients. Data access is guarded by staging RLS/RPC, but server-rendered route authorization and anonymous/candidate route tests are not yet evidenced.
- Bank-soal listing uses `get_admin_questions()`; question writes use direct table CRUD protected by OTP-gated RLS. Materials use direct CRUD protected by OTP-gated RLS. Users are read/search/paginated through `admin_list_students`; no role/status mutation was found in the reviewed module. Analytics and transactions are read-only; payment reads use the approved non-sensitive column allowlist.
- Dashboard aggregate reads and participant isolation have not been exercised with synthetic authenticated identities in this execution.

Secret and runtime status:
- Custom staging secrets `RESEND_API_KEY`, `OTP_FROM_EMAIL`, and `OTP_PEPPER` remain UNKNOWN / NOT VERIFIED. The available tools do not provide Edge Function secret inventory or authenticated Dashboard access. Do not infer secret presence from an ACTIVE function.
- No authenticated Edge Function invocation, mailbox receipt, synthetic Auth identity, browser session, or Android device was available. OTP send/receive/valid/wrong/expired/replay/cooldown/rate-limit/max-attempts/status/session-expiry/logout/revocation/old-token tests and all CRUD/row-isolation/CAT/payment E2E remain NOT RUN.
- Production `xrkrzzfcyobrcauxtzaj` remains read-only; its 19 migration records include `20261205181758`. Never replay that migration. No production deployment or config change was performed.

Status remains **P1 BLOCKED / Website Admin NOT READY FOR ACCEPTANCE**. Do not merge either PR, deploy production, or report completion until the staging secrets, real OTP flow, negative authorization, logout revocation, full CRUD/row isolation, and current-head CI/E2E evidence are all verified.

## PRODUCTION effective ACL recheck — 7 Dec 2026

Read-only `has_table_privilege` and `has_column_privilege` checks were repeated on `xrkrzzfcyobrcauxtzaj`. This refines earlier targeted findings:
- The five earlier targeted checks now return false: anon SELECT `exam_attempts`; authenticated DELETE `profiles`; authenticated TRUNCATE `questions`; authenticated SELECT `payment_orders.payment_url`; authenticated SELECT `payment_orders.provider_payload`.
- This does **not** mean production ACL is least-privilege. Broad explicit table ACL remains on the reviewed public tables. Examples: anon has SELECT on `learning_materials`, `profiles`, and `user_subscriptions`; authenticated retains DELETE/TRUNCATE on `exam_attempts`, `learning_materials`, `payment_orders`, `profiles`, and `user_subscriptions`; anon/authenticated also retain various INSERT/UPDATE/DELETE/REFERENCES/TRIGGER/MAINTAIN grants. RLS may restrict row visibility and DML, but it does not neutralize TRUNCATE or remove unnecessary grants.
- Production postgres-created default ACL remains broad for future sequences (`USAGE/SELECT`), functions (`EXECUTE` to anon/authenticated), and tables (broad DML/REFERENCES/TRIGGER/TRUNCATE/MAINTAIN). Platform-managed supabase_admin defaults are also broad; do not alter these without vendor guidance and evidence of application object ownership.
- No public sequences currently exist. Staging has the same residual postgres-created future sequence default ACL; the staging public-default candidate closed future table/function grants only.
- Production `get_admin_questions()` remains SECURITY DEFINER with `search_path=public, pg_temp` and checks only `app_metadata.role=admin`, not verified OTP. Production `admin_list_students()` checks the OTP table only conditionally when it exists; the OTP table is absent in production, so the verified-session check is not effective. Production has no admin-email-otp Edge Function.
- The source for applied production migration `20261205181758` is archived under `supabase/recovered_migrations`; never replay it. Existing migration ledger, not the repository's active migration filenames, remains authoritative for applied status.

No production writes were performed. Treat the residual ACL and missing production OTP as critical release blockers; propose narrow forward-only candidates for review and test them on staging only. Do not mass-revoke, modify supabase_admin defaults, or deploy production.

## Follow-up execution — 9 Dec 2026

- Applied a narrowly scoped STAGING-only default ACL migration, ledger version `20261209145417`, for future public-schema sequences created by postgres: `ALTER DEFAULT PRIVILEGES ... REVOKE ALL PRIVILEGES ... FROM anon, authenticated`. Existing sequences are not modified; service_role and supabase_admin defaults are preserved.
- Verification: disposable public probe sequence returned false for anon/authenticated USAGE, SELECT, and UPDATE; service_role retained USAGE and UPDATE. Probe was dropped. The staging migration ledger now contains 23 entries. Production ledger and schema remain untouched.
- Migration source: `supabase/migrations/20261209145417_staging_postgres_sequence_default_acl.sql` on this branch. It is explicitly a staging-only candidate and must not be replayed in production.
- Ported the existing PR #8 logout/revocation source into PR #4: shared web helper, web auth gate, Edge Function logout action, APK auth service, and APK dashboard now use server revocation before Auth signOut. This was a source integration only; the STAGING Edge Function was not deployed.
- STAGING secrets `RESEND_API_KEY`, `OTP_FROM_EMAIL`, `OTP_PEPPER` remain UNKNOWN / NOT VERIFIED. No live OTP, route, CRUD, or device E2E was run. No production writes/deployments were performed.
- PR #4 remains the sole integration path. The source port is not a full PR #8 merge; review all overlapping files and branch history before any merge.
### CI result — 9 Dec 2026
- GitHub Actions run `48330027178` completed SUCCESS: Flutter analyze PASS, Flutter tests PASS (2/2), staging client config step PASS. Staging APK build and artifact upload were SKIPPED because repository variables `SUPABASE_STAGING_URL` and `SUPABASE_STAGING_PUBLISHABLE_KEY` are unset. No APK artifact was generated.
- PR #8 Vercel status was still PENDING at last check. PR #4 Vercel status is SUCCESS.
- STAGING Edge Function `admin-email-otp` remains ACTIVE version 1; updated logout source is not deployed.

### Runtime verification correction — 9 Dec 2026
Read-only fetch of STAGING `admin-email-otp` confirms ACTIVE version 1, `verify_jwt=true`, and deployed `index.ts` exactly matches the current PR #4 source text (10,895 characters), including `action=logout` challenge consumption and verified-session deletion. This supersedes earlier wording that deployment was pending. Runtime source parity is established; actual OTP send/receive/verify and logout revocation transaction are still NOT tested. Secret presence remains UNKNOWN / NOT VERIFIED.

### Preview anonymous-route smoke test — 9 Dec 2026
- PR #4 preview routes `/admin`, `/admin/dashboard`, `/admin/pengguna`, `/admin/soal`, `/admin/materi`, `/admin/analitik`, `/admin/transaksi`, `/api/health`, and `/` all redirected anonymously to Vercel login (302); no application content or participant/admin data was exposed.
- This is Vercel platform-level protection only, not proof of the application-level admin login/OTP guard. Vercel browser sign-in setup has been initiated so the preview can be reached without creating an app admin session; rerun route tests after sign-in is saved.
