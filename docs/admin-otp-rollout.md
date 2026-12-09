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
