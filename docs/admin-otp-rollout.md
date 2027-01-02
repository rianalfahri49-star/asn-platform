# Admin email OTP rollout

This rollout is intentionally staged. Do not apply the OTP database migration until the sender is verified and the Edge Function secrets are configured. Applying the migration before the email sender is ready can block administrator access.

## Required setup

1. Verify an email-sending domain with Resend and choose a sender address on that domain.
2. Configure the Supabase Edge Function secrets for `admin-email-otp`:
   - `RESEND_API_KEY`
   - `OTP_FROM_EMAIL` (the verified sender address)
   - `OTP_PEPPER` (a unique, high-entropy random value; keep it private)
   - Confirm the function runtime has `SUPABASE_URL`, `SUPABASE_ANON_KEY`, and `SUPABASE_SERVICE_ROLE_KEY` available.
3. Deploy `supabase/functions/admin-email-otp`.
4. Apply migration `202611240004_admin_email_otp.sql` only after steps 1–3 are complete.
5. Test email/password + OTP on the website and APK Admin. Confirm that an unverified session is denied access to every admin RPC and table, and that a verified session expires after eight hours.
6. Keep the integration pull request in draft until these tests pass.

## Important

- Never put secret values in GitHub, source code, chat, or client-side environment variables.
- Never expose the service-role key to the browser or APK.
- Google OAuth is deliberately excluded from this rollout and can be handled later from a computer.
- The migration is tracked but is not applied to production yet.

## Execution snapshot — 7 Dec 2026

Read-only audit against the current project state:
- GitHub `main`: `75244020ddb50ad453dc255b5fecea32e20ba739`.
- PR #4 head: `1bdf2c118d7d4dce5b10521227517c8698cfe71f`; branch is 22 commits ahead / 13 behind current main. No merge, reset, force-push, or branch rewrite was performed.
- STAGING `dnlrktjcgkpowzbmntss`: ACTIVE_HEALTHY; 22 migration records; `admin-email-otp` ACTIVE v1 with `verify_jwt=true`. The OTP schema is already recorded in staging; do not replay its migration.
- PRODUCTION `xrkrzzfcyobrcauxtzaj`: 19 migration records, including `20261205181758`; do not replay it. No production migration, function, secret, auth, or config change was made.
- STAGING custom secret presence for `RESEND_API_KEY`, `OTP_FROM_EMAIL`, and `OTP_PEPPER` is UNKNOWN / NOT VERIFIED. The available execution tools do not expose Edge Function secret inventory or a signed-in Dashboard session. Verify/configure these three names in Supabase Dashboard > Edge Functions > Secrets using staging-only values; never share values in chat or GitHub.
- No live send/receive/verify test, negative OTP test, synthetic-user CRUD, browser route test, or Android device test was run in this execution. No E2E PASS is claimed.

## Integration and acceptance gaps found

- PR #4 still calls Supabase Auth `signOut()` directly in the web routes and its OTP function source does not contain the server-side `logout` action. PR #8 already contains the shared `app/admin/admin-session.ts`, Edge Function revocation action, and mobile revocation-before-signOut implementation. Consolidate that existing PR #8 implementation into PR #4; do not create a second logout mechanism.
- PR #4 source-level bank-soal listing uses `get_admin_questions()`; direct CRUD on `questions` relies on OTP-gated RLS. Material CRUD similarly relies on OTP-gated RLS. This is source review only, not runtime acceptance.
- Dashboard, analytics, and transactions are read-oriented. User management is read/search/paginated through `admin_list_students`; role/status mutation was not found in the reviewed implementation. Confirm whether that mutation is in an approved server-side contract before claiming participant administration CRUD.
- Admin pages are client-rendered and use browser Supabase clients. Database RLS/RPC guards are present in staging, but server-rendered route authorization and route-level anonymous/candidate tests remain unverified.
- Branch sync remains pending. PR #4 and PR #8 both diverge from main by 13 commits; PR #8 is 62 commits ahead / 1 behind PR #4. Do not blindly merge/rebase until the main-only commits and overlapping files are reviewed.

Acceptance remains BLOCKED until secrets are verified, OTP email and negative tests pass, logout/revocation is integrated and tested across web/mobile, all required module CRUD/allowlists and row isolation pass, and current-head CI/E2E evidence is attached. Production remains untouched.

## Follow-up execution — 9 Dec 2026

- Ported the existing PR #8 shared admin logout/revocation implementation into PR #4 (no duplicate mechanism): added `app/admin/admin-session.ts`; updated `app/admin/admin-auth-gate.tsx`, `supabase/functions/admin-email-otp/index.ts`, `apps/admin_mobile/lib/features/auth/admin_auth_service.dart`, and `apps/admin_mobile/lib/features/dashboard/dashboard_screen.dart`.
- Web back-to-login and APK logout now invoke Edge Function `action=logout` and require a successful server revocation response before Supabase Auth signOut.
- The PR #4 Edge Function source now contains logout revocation of outstanding challenges and the verified-session row. **The function has not been deployed to STAGING**; do not treat source changes as runtime activation.
- No OTP email send/receive/verify test was possible. The three STAGING secrets remain unverified, and the Edge Function secret inventory/deployment action is unavailable in this session.
- PR #4 remains the sole integration path. This source port is not a full merge/rebase of PR #8 and must be reviewed against the complete branch diff before merge.
- Staging-only default ACL candidate for postgres-created future public sequences was applied and verified as migration version `20261209145417`; migration source is committed on PR #8. A disposable probe sequence confirmed anon/authenticated have no USAGE/SELECT/UPDATE, while service_role retains USAGE/UPDATE. Probe sequence was dropped. Production was untouched.
- Acceptance remains BLOCKED pending staging function deployment after secret verification, live OTP and negative tests, route and CRUD E2E, and final CI.
### CI result — 9 Dec 2026
- GitHub Actions run `48330017617` completed SUCCESS: Flutter analyze PASS, Flutter tests PASS (2/2), staging client config step PASS. Staging APK build and artifact upload were SKIPPED because repository variables `SUPABASE_STAGING_URL` and `SUPABASE_STAGING_PUBLISHABLE_KEY` are unset. No APK artifact was generated.
- PR #4 Vercel status is SUCCESS. This does not replace browser route/E2E or OTP backend tests.
- STAGING Edge Function `admin-email-otp` remains ACTIVE version 1; no deploy of the updated logout source has occurred.

### Runtime verification correction — 9 Dec 2026
A read-only fetch of the deployed STAGING Edge Function `admin-email-otp` confirms it is ACTIVE (version 1, `verify_jwt=true`) and its deployed `index.ts` is an exact byte-for-byte text match with the current PR #4 source (10,895 characters). It includes `action=logout`, challenge consumption, and verified-session deletion. Therefore the previous note saying the logout source was not deployed is superseded. This confirms deployed source parity, **not** successful live OTP email delivery or a successful revocation transaction. Custom secrets remain unverified and live tests remain NOT RUN.

### Preview anonymous-route smoke test — 9 Dec 2026
- Tested the PR #4 Vercel preview without signing in at `/admin`, `/admin/dashboard`, `/admin/pengguna`, `/admin/soal`, `/admin/materi`, `/admin/analitik`, `/admin/transaksi`, `/api/health`, and `/`.
- Every route redirected to Vercel login (302); no application content or participant/admin data was exposed.
- This proves Vercel preview access protection only. It does **not** test the app's own login/OTP gate or anonymous behavior behind the Vercel edge.
- Vercel preview requires an authenticated Vercel browser session to reach the application. A secure browser sign-in setup was initiated; after it is saved, rerun these route tests with Vercel SSO active but without an app admin session to test application-level gating.


## Website Admin Web execution — 10 Dec 2026

### Implemented on PR #4
- Consolidated the existing signOutAdmin() revocation-before-Supabase-signOut helper into all Website Admin Web logout entry points: dashboard, shared data view (participants/analytics/transactions), question bank, and materials. Failed server revocation is surfaced and does not silently clear the local session.
- Added a dedicated Admin Web CI workflow at .github/workflows/admin-web.yml with npm dependency install, ESLint, TypeScript typecheck, Next.js production build, and Playwright route-guard tests.
- Added Playwright coverage for /admin redirect and unauthenticated access to dashboard, participants, question bank, materials, analytics, and transactions.
- Associated the Email and Password labels with their inputs for accessible form labels and stable Playwright selectors.

### Verified results
- PR #4 head at the time of this report: 50467ef29d54ab5bfcfa4a255d75a93c20994ac1.
- GitHub Actions Admin Web CI run #5 (48472788619): SUCCESS — lint PASS, typecheck PASS, Next.js build PASS, Playwright route guards PASS (7 tests total: admin index redirect + 6 protected routes).
- Vercel Preview for commit 50467ef: READY — https://suksescpns-nleckhjwl-rokok-sin.vercel.app.
- Earlier Admin Web CI run #4 (48472400832) passed lint/typecheck/build but Playwright failed because the form labels were not associated with the inputs. The markup was corrected in 50467ef; run #5 is the passing rerun.
- These are web-specific checks. Flutter/APK workflow results are not counted as Website Admin Web evidence.

### STAGING security review (read-only)
- STAGING project dnlrktjcgkpowzbmntss is ACTIVE_HEALTHY and has 23 migration records. admin-email-otp is ACTIVE v1 with verify_jwt=true.
- RLS policies inspected for profiles, questions, learning_materials, exam_attempts, payment_orders, and user_subscriptions apply the OTP verification predicate to admin-only access.
- admin_list_students(text,integer,integer) and get_admin_questions() are SECURITY DEFINER with empty search_path, owner postgres, no anon EXECUTE, and explicit trusted admin-role + verified-session checks.
- The admin transaction view's column selection matches the STAGING authenticated SELECT allowlist for payment_orders; restricted provider payload/payment URL fields are not included.
- Security-definer inventory shows the OTP challenge RPCs are service_role-only; the public leaderboard is the only inspected SECURITY DEFINER RPC executable by anon and is intended as a public aggregate. This is metadata/policy review, not a full adversarial function test.
- No STAGING DDL, grants, RLS, RPC, secrets, or Edge Function deployment was changed in this execution. Production was not accessed for writes.

### Remaining blockers — acceptance is NOT COMPLETE
- OTP secrets RESEND_API_KEY, OTP_FROM_EMAIL, and OTP_PEPPER remain UNKNOWN / NOT VERIFIED. No live email send, receive, valid verify, wrong-code, expiry, replay, cooldown, rate-limit, session-expiry, or revocation transaction test was performed.
- No signed-in Vercel preview browser session was available for manual app-level browser verification behind Vercel SSO. CI Playwright covers unauthenticated route gates only.
- No authenticated admin CRUD, candidate/anon negative matrix against live STAGING, row isolation, or payment data HTTP E2E was performed.
- Participant listing supports server-side search and pagination, but participant role/status mutation is not present in the reviewed web implementation and no approved role-management Edge Function/RPC was found.
- No package catalog table or package-management RPC exists in the inspected STAGING public schema. Premium remains represented through user_subscriptions.package_id; do not invent a package CRUD backend or website checkout.
- Analytics and transactions are capped at 500 rows without server pagination. Question search/category filtering is client-side after loading the complete RPC result; question and material lists have no server pagination, and materials have no search filter.
- Responsive layout was source-reviewed (desktop sidebar, mobile horizontal nav, responsive grids and horizontally scrollable tables), but authenticated dashboard/module visual tests at desktop/tablet/mobile widths remain NOT RUN.
- The repository does not expose a discoverable MASTER-SKILL file at the checked main paths; the current docs/project-governance/MASTER-COORDINATION-PLAN.md and Issue #6 coordination decisions were used as the governing references.
- PR #4 remains DRAFT and unmerged. Branch remains divergent from main; no rebase, reset, force-push, merge, or production write was performed by the Website Admin implementation work.

Decision: NO-GO for completion/release. The Website Admin Web lint, typecheck, build, and anonymous route-guard Playwright checks pass, but live OTP, authenticated E2E, complete package/role functionality, module pagination/filtering, and responsive authenticated verification remain outstanding.


### Production deployment incident correction — 10 Dec 2026
- A GitHub file-creation call for .github/workflows/admin-web.yml omitted the branch argument and briefly committed that workflow file directly to main. The file was immediately removed by a revert commit; current main is e5c301a7f16affc125ac383bb44714642ef2cc52 and the workflow file is not present on main.
- Vercel automatically deployed the resulting main head to the Production target. Current production deployment dpl_FbgtnzC19erY4ABPBqyZD8HRPhJx is READY and points at e5c301a7. This was an unintended production redeployment; no Supabase Production database, migration, RLS, secrets, or Edge Function write was performed.
- The previous production deployment was b58d148a05454a20fc029c256e8694a707001319 (dpl_9aSx239ZPmAuUwK5NEHFHzRQNxsm). Comparing b58d148 to e5c301 shows 15 commits ahead / 12 files changed, including existing main-branch page metadata/layout, robots, sitemap, and MASTER-COORDINATION-PLAN changes. The transient workflow add/revert itself nets to no workflow-file change, but the automatic deployment also shipped the main-branch changes already present after b58d148.
- No rollback was attempted because reverting to the previous production deployment could undo other workstream changes already committed to main. Master Chat must review the production deployment and decide whether to retain it or authorize a rollback after cross-workstream impact review.
- This incident is separate from the PR #4 Website Admin Preview deployment and is explicitly disclosed; do not claim that Vercel Production was untouched.


## Follow-up security fix — atomic OTP consume (21 Dec 2026)

A code review identified a time-of-check/time-of-use race in the previous `verify` flow: the Edge Function checked `expires_at` in JavaScript, then performed a later UPDATE that did not include an expiry predicate. A request delayed by database row-lock contention could therefore consume a code after its five-minute expiry.

The PR #4 branch now contains:
- `supabase/migrations/20261221120000_admin_otp_atomic_consume.sql`: service-role-only RPC `admin_consume_email_otp_challenge`.
- `supabase/functions/admin-email-otp/index.ts`: verification calls the RPC. The RPC locks the challenge row first, then compares expiry with PostgreSQL `clock_timestamp()`; it returns a consumed timestamp only if the challenge is still valid, unused, and its hash/attempt count/session identity still match.
- The verified admin session expiry is derived from the database consumption timestamp, not the earlier application-side time.

This is a forward-only migration candidate. It has **not** been applied to STAGING or Production, and the updated Edge Function has **not** been deployed. Do not deploy the function before the migration is applied to STAGING.

### Required regression test (STAGING only, disposable admin test account)

1. Create a disposable OTP challenge for a dedicated test admin user/session using the existing service-role-only challenge RPC. Record only the challenge UUID; do not log the code or hash.
2. In SQL session A, lock that challenge row with `SELECT ... FOR UPDATE` and keep the transaction open beyond the challenge expiry.
3. Before expiry, in SQL session B call `admin_consume_email_otp_challenge(...)` with the correct challenge/user/session/hash/attempt values. It must block behind session A.
4. After the expiry time has passed, commit session A.
5. Session B must return zero rows, the challenge must not create a row in `admin_verified_sessions`, and the Edge Function must not report success.
6. Repeat with a fresh, unexpired challenge and no lock contention. The RPC must return exactly one consumed timestamp; a second call must return zero rows.
7. Also test wrong hash, wrong user, wrong session, changed attempts, consumed challenge, and concurrent duplicate verification. Only one verifier may receive a consumed timestamp.

This regression must be automated or recorded with query outputs before marking the issue resolved. A source change alone is not proof of runtime behavior.
