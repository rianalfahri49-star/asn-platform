# Stage 2 — Performance, security, backup and deployment readiness audit

**Audit date:** 28 December 2026  
**Scope:** Read-only review of Next.js/Vercel and Supabase Production + Staging.  
**No Production mutation, migration, backup restore, deployment, or secret access was performed.**

## 1. Executive summary

- Both Supabase projects reported `ACTIVE_HEALTHY` at audit time.
- Production Supabase advisors returned 1 anon-callable SECURITY DEFINER warning, 5 authenticated-callable SECURITY DEFINER warnings, and leaked-password protection disabled.
- Staging advisors returned 1 anon-callable and 9 authenticated-callable SECURITY DEFINER warnings. The OTP challenge/session tables have RLS enabled with no policies; this may be intentional if service-role-only, but effective grants must be verified before classifying as safe.
- Performance advisors report multiple permissive policies in both environments, RLS init-plan inefficiencies in Staging, and several unused indexes. Unused-index findings are informational and must not trigger automatic index removal.
- Health advisors returned no lints for either project. This is not equivalent to a tested backup/restore or an application SLO.
- Vercel Git project is linked to `rianalfahri49-star/asn-platform` under Hobby plan. Recent preview deployments include READY and BUILDING states; this does not establish production health or performance.
- Next.js source includes basic security headers and a simple health endpoint, but the health endpoint is a liveness response only and does not check Supabase, payment provider, or CAT dependencies.

## 2. Supabase advisor findings

### Production project `xrkrzzfcyobrcauxtzaj`

**Security**
- 1 anon-callable SECURITY DEFINER function: `public.get_leaderboard()`.
- 5 authenticated-callable SECURITY DEFINER functions: `admin_list_students`, `get_admin_questions`, `get_exam_review`, `get_leaderboard`, `submit_exam_attempt`.
- Leaked Password Protection is disabled.

**Performance**
- 5 unused-index INFO findings: `payment_orders_user_idx`, `questions_published_idx`, `exam_attempts_user_date_idx`, `user_subscriptions_user_id_idx`, `idx_user_study_activity_user_date`.
- 6 multiple-permissive-policy warnings on SELECT for `exam_attempts`, `learning_materials`, `payment_orders`, `profiles`, `questions`, `user_subscriptions`.

**Health**
- No advisor lints returned.

### Staging project `dnlrktjcgkpowzbmntss`

**Security**
- 2 RLS-enabled/no-policy INFO findings: `admin_email_otp_challenges`, `admin_verified_sessions`. Confirm service-role-only grants and absence of unintended client access.
- 1 anon-callable SECURITY DEFINER function: `get_leaderboard`.
- 9 authenticated-callable SECURITY DEFINER functions: `admin_list_students`, `get_active_exam_session`, `get_admin_questions`, `get_exam_review`, `get_leaderboard`, `save_exam_session`, `start_exam_session`, `submit_exam_attempt`, `submit_exam_session`.

**Performance**
- 8 RLS auth init-plan warnings. Advisor recommends wrapping stable auth function calls in scalar SELECT where appropriate; any change requires policy behavior regression tests.
- 6 unused-index INFO findings, including `exam_sessions_user_active_idx`.
- 6 multiple-permissive-policy warnings on SELECT for the same six business tables listed above.

**Health**
- No advisor lints returned.

### Interpretation and required controls

SECURITY DEFINER being executable by a client role is not automatically a vulnerability if the function is intentionally exposed and has strict internal authorization checks. The advisor finding is a review trigger, not proof of exploitability. Review each function body, grants, JWT checks, search_path, RLS bypass implications, and negative/positive role tests before changing grants or function security mode. Do not revoke access to CAT RPCs or public leaderboard functionality without checking all four client dependencies.

## 3. Next.js and API source review

### Positive controls observed
- `next.config.ts` disables the powered-by header.
- Global headers include `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: strict-origin-when-cross-origin`, a restrictive Permissions Policy, and HSTS.
- `app/api/health/route.ts` returns a no-store JSON liveness response.
- Payment webhook validates Midtrans signature using SHA-512 and timing-safe comparison before calling the database RPC.

### Gaps / validation items
- The health endpoint always returns `status: ok` without dependency checks. It is not a readiness probe.
- No dedicated error-monitoring SDK or performance-observability package is declared in the root `package.json`; verify whether monitoring is configured externally in Vercel.
- No explicit automated Lighthouse/Core Web Vitals budget was found in the inspected root package scripts.
- Payment creation and webhook flows require deeper replay/idempotency, rate-limit, provider-timeout, reconciliation, and failure-path testing. This source review is not a payment security acceptance test.
- Review whether Content Security Policy is configured at the Vercel/project layer; it was not present in the inspected `next.config.ts` headers.
- Confirm font loading and image optimization against the deployed preview; source inspection alone cannot quantify performance.

## 4. Vercel deployment and project audit

- Vercel team: `rokok sin`, plan: Hobby.
- Git-linked project: `suksescpns`, repository `rianalfahri49-star/asn-platform`.
- Recent deployment history included READY previews for the Stage 1 documentation branch and Website User CAT branch; Stage 2 audit preview was BUILDING at observation time.
- Documentation PR previews are not Production releases.
- Hobby plan constraints and usage should be considered before introducing additional monitoring, build concurrency, or load testing.
- No environment variable values were read or exposed.

## 5. Backup, restore, and rollback

- No backup restore was executed.
- Supabase advisor output does not establish backup retention, PITR entitlement, export completeness, or restore RTO/RPO.
- Vercel preview history demonstrates deployment artifacts exist but does not prove a tested production rollback.
- Required owner evidence before closing this area:
  1. Supabase plan/backup retention and PITR configuration for both projects.
  2. Most recent successful backup timestamp and retention window.
  3. A documented restore drill on an isolated project with measured RTO/RPO.
  4. Migration rollback/forward-fix procedure and a known-good deployment reference.
  5. Verification that restored database and application versions are compatible.
- Do not run restore, reset, rollback, or Production migration as part of a read-only audit.

## 6. Access and integration boundaries

- Supabase Production and Staging are separate active projects in `ap-southeast-1`.
- Website User and Website Admin use the Next.js application; APK User is native Kotlin on `main`; APK Admin source reviewed here lives on the separate `feat/admin-mobile-flutter` branch.
- The APK Admin branch is not assumed integrated into `main`; do not mass-merge or rebase due known path divergence.
- Supabase remains the source of truth. All client-facing access must be authorized by grants, RLS and server-side function checks, not UI visibility.
- Exact role/permission acceptance still requires synthetic user/admin/anon JWT tests per table and RPC.

## 7. Stage 2 checklist update

| Item | Status | Evidence |
|---|---|---|
| Website User UI/UX source review | Partial | Stage 2 UI audit report; no browser visual test |
| Website Admin UI/UX source review | Partial | Admin page source review; no keyboard/viewport runtime test |
| APK User UI/UX source review | Partial | Kotlin source review; no emulator/TalkBack test |
| APK Admin UI/UX source review | Partial | Flutter branch source review; no device accessibility run |
| Responsiveness | Partial | Source review only; leaderboard mobile overflow risk |
| Accessibility | Partial | Source review only; contrast, focus, zoom, screen-reader tests pending |
| Performance | Partial | Supabase advisors and package/config source review; no load test or CWV measurements |
| Monitoring | Partial | Basic liveness endpoint found; external Vercel monitoring configuration not yet proven |
| Backup configuration | Blocked | Backup retention/PITR settings not verified |
| Rollback procedure | Partial | Vercel deployment history exists; no database restore or rollback drill |
| Role/access matrix | Partial | Workstream boundary documented; per-RPC/table JWT acceptance pending |
| Supabase integration | Partial | Both projects active; end-to-end client and payment acceptance pending |
| Vercel preview/deployment | Partial | Git link and recent preview history verified; Stage 2 preview was BUILDING |
| Security documentation | Partial | Security headers and Supabase advisor findings captured; CSP and full RPC review pending |

## 8. Priority recommendations

1. **P0:** Keep Admin OTP Production NO-GO until OTP enforcement, all admin entry points, and positive/negative E2E are accepted.
2. **P0:** Complete CAT APK migration to server-authoritative sessions before relying on client-side duration or submission.
3. **P1:** Review Production SECURITY DEFINER functions and leaked-password protection with function-by-function regression evidence. Do not mass-revoke EXECUTE.
4. **P1:** Verify Staging OTP table effective grants are service-role-only.
5. **P1:** Run authenticated participant/admin/payment regression and per-user isolation tests.
6. **P2:** Add application readiness checks and explicit monitoring/error reporting after agreeing SLOs and budget.
7. **P2:** Obtain backup/PITR configuration evidence and conduct isolated restore drill.
8. **P2:** Run Lighthouse/Core Web Vitals and Android performance/accessibility tests on release candidates.
9. **P2:** Document tested database forward-fix/rollback and Vercel rollback procedures.

## 9. Decision

**Stage 2: PARTIALLY COMPLETE.** Static UI/UX, configuration, Vercel history, and Supabase advisor audits have been performed. Runtime visual/accessibility, load, payment, backup/restore, and full permission acceptance remain open. No Production changes or release approvals were made.
