# Execution Checkpoint — Sukses CPNS × MAEOS

**Audit date:** 3 January 2027 (Asia/Jakarta)  
**Repository:** `rianalfahri49-star/asn-platform`  
**Audit method:** live read-only GitHub, GitHub Actions, Vercel, and Supabase inspection; Staging read-only regression execution.  
**Safety:** No PR merge, Production migration, Production DDL/DML, secret update, auth configuration change, or Production deployment was performed.

## 1. Executive status

- Website User: **PARTIALLY DONE / NO-GO**.
- Website Admin: **PARTIALLY DONE / NO-GO**.
- Supabase Staging security candidate: **PARTIALLY VERIFIED**; three read-only regression scripts passed.
- Supabase Production security: **NO-GO**; broad client privileges and role-only Admin RLS remain.
- Question bank: **STRUCTURAL/REPETITION GATE PASS**, academic review not established.
- MAEOS Phase 1: **PARTIALLY VERIFIED**; operational end-to-end status not established.
- Android: **PAUSED**.
- Production: unchanged.

## 2. Current GitHub and CI evidence

Repository default branch is `main`; current observed main SHA is `d5644a4ce67794c2d0b8c6a7384c54b0a68ae462`.

### Website User — PR #7

- Branch: `fix/website-user-timer-reliability`.
- Current PR head: `2e78ece70144a2bdbc6b801998ecc9972b1668f1`.
- PR remains OPEN / DRAFT / UNMERGED.
- GitHub Actions run #53132770557 completed SUCCESS; both `quality` and `browser-e2e` jobs succeeded.
- Vercel Preview deployment `dpl_DsBXvH2DGZ19PHWR4dsSkdPjvSxb` for the same SHA is READY.
- Current compare against main: 80 commits ahead, 6 behind; status diverged.
- Release blockers: real authenticated participant A/B isolation; real CAT start/autosave/recovery/retry/idempotent parallel submit; real signup/email confirmation/password reset; interactive Preview QA; Preview-to-Staging environment targeting evidence.
- CI E2E success is not evidence of real Supabase authenticated transaction coverage unless the tests explicitly exercise live credentials and data. Do not infer that from the run summary.

### Website Admin — PR #4

- Branch: `feature/admin-console-integration`.
- Current PR head: `b6440d68db5883918ba6563a3fe09101b7761a2c`.
- PR remains OPEN / DRAFT / UNMERGED.
- GitHub Actions run #53266148557 completed SUCCESS. Admin Web job passed lint, typecheck, build, and 14 Playwright tests.
- Latest Admin Preview deployment for the same SHA is READY.
- Current compare against main: 62 commits ahead, 19 behind; status diverged.
- OTP client-flow Playwright tests are mocked. Live Resend email, real OTP database consume, real RLS enforcement through HTTP, and session revocation with live auth identities remain unverified.
- APK workflow was triggered by shared PR automation; Android remains paused and no APK code changes are part of this Admin Web test evidence.

### Related security and CAT PRs

- PR #8: base P1 security candidate, DRAFT.
- PR #15: unconditional OTP guards for `admin_list_students` and `get_admin_questions`, DRAFT.
- PR #18: approved CAT duration hard cap of 100 minutes, DRAFT. Its Staging migration and SQL regression are recorded PASS.
- PR #20: remaining Production privilege, SECURITY DEFINER search_path, and Admin OTP RLS candidate, DRAFT.
- Do not merge stacked PRs independently without dependency review and Master approval.

## 3. Supabase live observations

Both projects were observed `ACTIVE_HEALTHY`:

- Production `xrkrzzfcyobrcauxtzaj`.
- Staging `dnlrktjcgkpowzbmntss`.

Migration ledger:
- Production: 19 records.
- Staging: 33 records.

Edge Functions:
- Production: no Edge Functions listed.
- Staging: `admin-email-otp` ACTIVE, version 2, `verify_jwt=true`.

### Effective privileges

A direct read-only `has_table_privilege` / `has_column_privilege` check confirmed the five previously reported narrow findings are now false in Production:
- anon SELECT on `exam_attempts`.
- authenticated DELETE on `profiles`.
- authenticated TRUNCATE on `questions`.
- client SELECT on `payment_orders`.
- client SELECT on `payment_orders.payment_url` and `provider_payload`.

However, the broader current Production matrix still shows:
- anon INSERT/UPDATE/DELETE and TRUNCATE/REFERENCES/TRIGGER on several application tables.
- anon SELECT on `profiles`, `learning_materials`, and `user_subscriptions`.
- authenticated direct writes on `exam_attempts`, `payment_orders`, `user_subscriptions`, and `user_study_activity`.
- client TRUNCATE/REFERENCES/TRIGGER on several application tables.
These are effective grants, not merely stale issue text. RLS is not a substitute for least-privilege grants.

Staging has the intended narrower privilege matrix. It retains authenticated content CRUD grants for questions/materials and profile self-service while denying direct writes to private attempts/payments/subscriptions/activity and denying client maintenance privileges.

### Admin OTP RLS

A live catalog comparison of the six Admin RLS policies found:
- Production: all six policies remain role-only; none references `private.is_admin_email_otp_verified()`.
- Staging: all six policies require `private.is_admin_email_otp_verified()`.

The Staging helper and guarded RPCs are present. Production has no OTP Edge Function and has not received the OTP migration. Do not claim Production Admin is OTP-protected.

### Read-only Staging regressions rerun in this checkpoint

The following scripts were fetched from branch `fix/security-production-grant-followup`, inspected as read-only DO-block assertions with no DDL/DML, and executed on Staging:
1. `supabase/sql/remaining_client_privileges_regression.sql` — completed without SQL exception.
2. `supabase/sql/production_client_write_privilege_regression.sql` — completed without SQL exception.
3. `supabase/sql/admin_otp_rls_policy_regression.sql` — completed without SQL exception.

These results validate catalog/privilege/policy assertions only. They do not replace live HTTP/authenticated OTP E2E.

### Current Supabase advisor findings

Production:
- Security Advisor: one anon SECURITY DEFINER warning for public `get_leaderboard()`; five authenticated SECURITY DEFINER warnings; leaked-password protection disabled.
- Performance Advisor: six multiple-permissive-policy warnings and five unused-index INFO findings.
- Health Advisor: no findings.

Staging:
- Security Advisor: two intentional service-role-only OTP tables with RLS and no client policies; one public leaderboard SECURITY DEFINER warning; nine authenticated SECURITY DEFINER warnings.
- Performance Advisor: eight RLS initplan warnings and six unused-index INFO findings.
- Health Advisor: no findings.

SECURITY DEFINER warnings require per-function authorization review; do not mass-revoke. Performance findings are not release blockers by themselves but should remain tracked.

## 4. Vercel

- Project `suksescpns`, framework Next.js.
- Website User Preview for current PR #7 head is READY.
- Website Admin Preview for current PR #4 head is READY.
- Project SSO protection is enabled for deployment URLs except custom domains.
- Environment variable values were not read. Preview-to-Staging Supabase targeting remains unverified.
- Deployment READY is not product release acceptance.

## 5. Question bank

PR #21 strict repetition quality gate remains DRAFT and mergeable.
- Latest merge-result run #53265778229 completed SUCCESS.
- Audit reported 14 files / 800 questions.
- `structuralAndQualityGateErrors=0`.
- `severeRepeatedOptionPhrases=0`.
- `severeRepeatedExplanations=0`.
- `qualityWarnings=0`.
- Unicode normalization preserves figural symbols; TIU-181–200 distractor sets were varied.
- This is a structural/repetition quality gate only. It does not establish factual answer correctness, academic approval, curriculum alignment, or psychometric validity.
- PR #10 curriculum/contents draft remains separate and must not be conflated with an approved production bank.

## 6. MAEOS Phase 1

Repository governance documents exist:
- `docs/project-governance/MASTER-SKILL-SUKSES-CPNS.md`.
- `docs/project-governance/MASTER-COORDINATION-PLAN.md`.
- GitHub Issue #6 remains the coordination backlog.

The `MAEOS_v0.1_foundation.zip` archive and complete Master Instructions / Agent Registry / Skill Library / Workflow Library were not located in the accessible current conversation/Library search or the checked repository governance/automation paths during this audit. Do not infer their contents or claim operational activation.

Phase 1 remains PARTIALLY VERIFIED until the foundation files are available and an end-to-end pilot demonstrates agent ownership, routing, tool permission boundaries, execution logging, failure handling, recovery, and independent QA evidence.

## 7. Priorities and next actions

### P0 — Release/security blockers
1. Review PRs #8, #15, and #20 as a dependency chain; Production remains unchanged.
2. Plan a coordinated Production forward-only migration and explicit approval for client privilege hardening and Admin OTP RLS.
3. Do not enable Production Admin OTP until schema, Edge Function, secrets, and both web/mobile client contracts are approved and tested.
4. Run real Staging synthetic identity tests for Admin OTP, negative authorization, participant A/B isolation, and CAT lifecycle.
5. Verify Website User Preview env targets Staging without exposing secret values.

### P1 — Product acceptance
1. Resolve PR #7 and PR #4 branch divergence against main using reviewed conflict resolution; do not blindly rebase or force-push.
2. Run live Auth and CAT journeys using synthetic accounts and a test mailbox.
3. Run Admin live email/OTP/expiry/replay/revocation and full CRUD tests.
4. Keep UI E2E mock tests clearly labelled as mock coverage.

### P2 — Content
1. Retain PR #21 repetition gate.
2. Complete subject-matter review of all 800 records, answers, explanations, and official curriculum/regulatory alignment.
3. Do not import or publish until academic review and Staging import verification are documented.

### P3 — MAEOS and documentation
1. Locate/provide the MAEOS v0.1 foundation archive from the Project/Library.
2. Validate registry and workflow modules against real tool execution.
3. Maintain one durable execution log and link evidence by commit/run/PR.

### P4 — Deferred
- Android remains paused.
- Cosmetic/SEO enhancements remain secondary to P0/P1 gates.

## 8. Safety and release decision

No Production data, schema, grants, RLS, Auth settings, Edge Functions, secrets, or deployments were changed in this checkpoint. No PR was merged.

**Release decision: NO-GO for Website User and Website Admin.**  
The current evidence supports successful CI and Preview builds, and stronger Staging security regression coverage, but does not yet prove live authenticated product journeys or Production security readiness.


## 9. Additional CAT Staging regression revalidation

After the initial checkpoint, two further read-only CAT regression scripts were inspected and executed on Staging:
- `supabase/sql/exam_sessions_regression.sql` — completed without SQL exception. Assertions cover server-authoritative session schema, RLS, unique active-session index, SECURITY DEFINER empty search_path, anon EXECUTE denial, active-session retry behavior, serialized/idempotent submit implementation, server deadline, autosave deadline, owner filters for session/review, and no direct client write policy.
- `supabase/sql/submit_exam_attempt_regression.sql` — completed without SQL exception. Assertions cover empty search_path, TKP option weights, category-specific scoring, answer-shape validation, authenticated EXECUTE, and anon EXECUTE denial.
- `supabase/sql/exam_sessions_100_minute_regression.sql` — completed without SQL exception. Assertions confirm the CAT start deadline and submitted duration cap are 6,000 seconds, using 60 seconds per question with a 100-minute hard cap.

These are static/catalog/function-definition regressions. They do not constitute a live authenticated CAT transaction, two-participant isolation test, actual autosave/recovery, or concurrent submit E2E. The P0 live acceptance blockers remain open.


## 10. CI log-level clarification

The current workflow logs were inspected, not only the summary badges:
- Website User browser job #164532813554 ran 17 Playwright tests and all 17 passed. These tests cover public route rendering at mobile/tablet/desktop viewport sizes, accessible labels/navigation, guest sample-question flow, free-package/no-checkout behavior, registration redirect, sitemap/robots. They do not log in to real Supabase accounts or prove real CAT transactions.
- Website Admin job #164955972725 ran 14 Playwright tests and all 14 passed. Its build/test environment uses `https://admin-web-test.supabase.co` and the explicit placeholder anon key `admin-web-playwright-anon-placeholder`; therefore the tests are mock/client-flow coverage, not live Supabase or OTP email tests.
- Both logs contain non-blocking dependency/runtime notices (including Node.js 20 action deprecation and `punycode` deprecation). These did not fail the jobs, but the workflow action runtime should be upgraded in a separately tested maintenance change.
- Content Bank Audit run #53265778229 log independently confirms 800 questions, zero structural/quality-gate errors, zero severe repeated option phrases, zero severe repeated explanations, and zero content quality warnings. A Node.js 20 action deprecation warning remains in the workflow log and is not a content-quality warning.


## 11. Vercel Preview environment targeting verified

Vercel environment-variable metadata was inspected without decrypting or displaying the client key:
- Website User branch `fix/website-user-timer-reliability`: `NEXT_PUBLIC_SUPABASE_URL` is Preview-only and branch-scoped; its configured value is `https://dnlrktjcgkpowzbmntss.supabase.co`.
- Website Admin branch `feature/admin-console-integration`: `NEXT_PUBLIC_SUPABASE_URL` is Preview-only and branch-scoped; its configured value is `https://dnlrktjcgkpowzbmntss.supabase.co`.
- Both therefore target the verified Staging project. The encrypted `NEXT_PUBLIC_SUPABASE_ANON_KEY` values were not decrypted or exposed.
- This closes the Preview-to-Staging URL configuration check for these two exact branch-scoped Preview targets. It does not prove successful Auth/OTP or CAT live journeys.


## 12. Staging Admin OTP deployed-source inspection

The live Staging Edge Function source was retrieved read-only:
- `admin-email-otp`, version 2, ACTIVE, `verify_jwt=true`.
- Source contains `send`, `verify`, `status`, and `logout` actions.
- Email sender and OTP pepper are read only from server-side environment variables; no secret values were retrieved.
- Verification delegates one-time challenge consumption to `admin_consume_email_otp_challenge`, with row-lock/expiry enforcement described in the source; wrong-attempt increments use a database RPC.
- Logout marks outstanding challenge consumed and deletes the verified-session row before returning success.
- This is source inspection, not a live HTTP delivery/verification/replay/expiry/revocation test. Secret presence and sender-domain validity remain unverified through the available connector. No function redeployment or secret mutation was performed.


## 13. Fresh release-readiness re-audit — 3 January 2027 (Batch 01)

### GitHub PR and branch state (live)
- PR #4 Website Admin: OPEN/DRAFT/UNMERGED, head `b6440d68db5883918ba6563a3fe09101b7761a2c`; 62 commits ahead / 19 behind `main`. The compare is `diverged`; mergeability metadata alone is not integration evidence.
- PR #7 Website User: OPEN/DRAFT/UNMERGED, head `eae98f7c21e963555af42ce711925b27e5d55a88`; 82 ahead / 6 behind `main`; `diverged`.
- PR #8 security base: OPEN/DRAFT, head `11245c6e617af050383f9933ad86694790845adb`; 74 ahead / 41 behind current PR #4; `mergeable=false`.
- PR #15 OTP RPC guard: OPEN/DRAFT, head `85cc4bc72dbbbe8567cabf5b91914c367b98a20d`; 5 ahead / 6 behind current PR #4.
- PR #18 CAT 100-minute cap: OPEN/DRAFT, head `bafb424eda98aae2f6dc098bce24dc77700747fa`; 9 ahead / 9 behind current PR #7.
- PR #20 Production grant/OTP RLS candidate: OPEN/DRAFT, head `c3c992058050c7085a6114a75b8f3d3afb6bc4af`; 17 ahead / 2 behind PR #8.
- PR #21 content quality gate: OPEN/DRAFT, head `c0a77e080ce42050fbbadf36679b4316406c3239`; 6 ahead / 8 behind its content base.
- PR #19 documentation coordinator: OPEN/DRAFT, head `f3327309701285c6a205981510568a29f1b0439f`; 45 ahead / 0 behind `main`.
- No blind rebase, merge, retarget, or force-push was performed. PR dependency chain remains #4 → #8, with #15 OTP RPC guards and #20 privilege/RLS follow-up requiring explicit reconciliation; #7 → #18 requires safe CAT-duration integration.

### Exact-head CI and Vercel evidence
- PR #7 exact head `eae98f7c21e963555af42ce711925b27e5d55a88`: Actions run #53331452449 COMPLETED/SUCCESS. Jobs `quality` and `browser-e2e` both passed; steps include lint, typecheck, unit tests, build, and Playwright. The browser suite is 17 public-route/UI tests, not live Auth or CAT transaction coverage. Vercel Preview deployment `dpl_2wRYYi4nGpTFoKeSV4p7WofeyqAd` for the exact SHA is READY.
- PR #4 exact head `b6440d68db5883918ba6563a3fe09101b7761a2c`: Admin Web run #53266148557 COMPLETED/SUCCESS; lint, typecheck, build, and 14 route/OTP mock-flow Playwright tests passed. Vercel Preview deployment `dpl_GjHKSeqDMTz6tMjbQbKS4Y4KWyCD` for the exact SHA is READY. This is not live Supabase/OTP/CRUD proof.
- PR #18 run #52874335322 SUCCESS; PR #21 run #53265778229 SUCCESS. PR #15 exact-head lookup found Admin Flutter APK run #52117384061 SUCCESS; PR #20 exact-head lookup found Admin Flutter APK run #53262709429 SUCCESS. These APK runs do not validate the SQL security migrations. No workflow run was found for PR #8 exact head.
- Both Web Preview targets were previously verified branch-scoped to Staging; the current Preview build state does not prove live product behavior.

### Fresh Supabase Production vs Staging findings (read-only)
- Both projects remain ACTIVE_HEALTHY. Production has 19 migration records through `20261205181758`; Staging has 33 through `20270101113817`.
- Production has no `admin_email_otp_challenges` or `admin_verified_sessions` tables and no Edge Function registered. Staging has both OTP tables and `admin-email-otp` ACTIVE v2 with `verify_jwt=true`.
- Six Production Admin RLS policies are still role-only; none includes `private.is_admin_email_otp_verified()`. Staging's corresponding six policies include the OTP helper in USING and, for ALL policies, WITH CHECK.
- Production's effective table grants remain materially broader than Staging. Across the seven application tables, Production still reports anon INSERT on 6 tables, UPDATE on 6, DELETE on 5, TRUNCATE on 5, REFERENCES on 6, TRIGGER on 6, and SELECT on 3; authenticated still reports INSERT on 6, UPDATE on 6, DELETE on 5, TRUNCATE on 5, REFERENCES on 6, TRIGGER on 6, and SELECT on 5. Some privileges are intended only in narrowly scoped Staging content/admin paths; Production's broad matrix fails least-privilege release acceptance. Staging has no anon writes and only public free-content SELECT; authenticated writes are limited to profile self-service and admin-content tables subject to OTP RLS, while attempt/payment/subscription/activity writes are denied.
- Production default ACLs for objects created by `postgres` still grant broad table DML/maintenance privileges to anon/authenticated and default function EXECUTE to PUBLIC/anon/authenticated. Staging's `postgres` defaults are narrowed. Both environments show broad default ACL entries for platform-managed `supabase_admin`; PR #20's existing candidate explicitly scopes `postgres` and leaves `supabase_admin` untouched. This is documented as a managed-role exception requiring owner/creation-path review, not permission to change Supabase-managed defaults blindly.
- Production Security Advisor still reports public `get_leaderboard()` SECURITY DEFINER (intentional opt-in endpoint pending documented exception), five authenticated SECURITY DEFINER RPC warnings, and leaked-password protection disabled. Production Health Advisor has no findings; Performance Advisor has six multiple-permissive-policy warnings and five unused-index INFO findings.
- Staging Security Advisor reports two RLS-enabled OTP tables without client policies (intentional service_role-only access), public leaderboard warning, and nine authenticated SECURITY DEFINER warnings. Per-function authorization review is required; do not mass-revoke.
- Candidate PR #20 migrations `20270101111420`, `20270101113010`, and `20270101113817` are recorded in Staging and its three read-only regression scripts passed in earlier execution. They are not present in Production. PR #15's two OTP RPC migrations are also recorded in Staging and its static negative tests reject synthetic admin claims without a verified OTP session.
- Staging OTP source v2 was inspected; secret presence, sender validity, live delivery, valid/wrong/expired/replay/rate-limit tests, and positive verified-admin session are still unverified. No mailbox connector or safe live OTP invocation was available in this batch.

### Batch 01 decision and work remaining
- Website User: NO-GO — exact-head CI and Preview PASS, but real Auth lifecycle, two-user row isolation, real CAT autosave/recovery/parallel submit/idempotency remain unproven.
- Website Admin: NO-GO — exact-head CI and Preview PASS, but live email OTP, expiry/replay/rate limit/revocation, non-admin denial, populated-data RLS, and CRUD are unproven.
- Security: NO-GO — Production still has broad client/default grants, role-only Admin policies, no OTP schema/function, and disabled leaked-password protection. Staging candidates are not Production approval.
- MAEOS Phase 1: PARTIALLY VERIFIED / NOT OPERATIONAL; no new foundation archive or runtime evidence was available.
- No Production operation, secret/config mutation, migration, merge, deployment, billing change, or persistent Staging DML was performed in this batch.
- Next safe actions: reconcile PR dependency history without blind rebase; add explicit default-ACL regression coverage for the application migration owner; review each SECURITY DEFINER body/grant against its documented contract; obtain an authorized Staging mailbox and verified secret configuration before live OTP E2E; obtain synthetic participant identities/test mailbox before A/B and full CAT E2E. Keep Production rollout as a separate explicit approval package.


## 14. Staging synthetic participant isolation and CAT RPC lifecycle — 3 January 2027

A transaction-scoped integration test was executed directly against Supabase STAGING `dnlrktjcgkpowzbmntss`. It created two synthetic Auth identities and associated profile/attempt/session rows inside a database transaction, switched to the `authenticated` database role with each identity's JWT claims, ran assertions, and rolled the entire transaction back. These are synthetic database identities, not real sign-ins through Supabase Auth or browser sessions.

### Participant A/B row isolation — PASS
- A could see exactly A's profile, attempt, and exam session; B's corresponding rows were invisible.
- B could see exactly B's profile, attempt, and exam session; A's corresponding rows were invisible.
- `get_active_exam_session()` recovered the correct owner session for each identity.
- `get_exam_review()` returned the owner's review row for each identity.
- Cross-user RPC probes in both directions rejected access to the other participant's review, save, and submit session operations. A separate probe returned the expected `Exam attempt not found` for A requesting B's attempt.
- The test ran under `SET LOCAL ROLE authenticated`, with synthetic JWT claims. No persistent rows were retained.

### CAT RPC lifecycle — PASS (transaction-scoped Staging integration)
For one synthetic participant and one published free Staging question:
1. `start_exam_session()` created a server-side session.
2. Repeating start returned the same active session ID (retry behavior).
3. The one-question deadline was exactly 60 seconds from the server timestamps.
4. `save_exam_session()` stored a valid answer snapshot.
5. `get_active_exam_session()` recovered the same session and saved answer snapshot.
6. `submit_exam_session()` created an attempt and marked the session submitted.
7. Repeating submit returned the same attempt ID (idempotency).
8. Session `attempt_id` matched the persisted attempt ID.
- Result JSON was captured from the transaction; the example score was 0 for the selected answer and question. The transaction was rolled back after assertions.
- A follow-up read-only check confirmed zero persistent synthetic Auth users, attempts, or sessions remained.

### Evidence boundary
This closes a meaningful database/RPC-level participant isolation and CAT lifecycle gap on Staging, but it is **not** live HTTP/Browser E2E and does not prove actual email registration/confirmation, password recovery, browser session persistence, network interruption recovery, or concurrent parallel submit from separate clients. Website User therefore remains NO-GO pending those remaining release gates.


## 15. Staging populated-data Admin authorization negative tests — PASS (3 January 2027)

A transaction-scoped test created a synthetic Admin identity, a synthetic participant, and one synthetic row in each protected data area: profiles, exam_attempts, questions (unpublished/premium), learning_materials (unpublished/premium), payment_orders, and user_subscriptions. It then used `SET LOCAL ROLE authenticated` with an Admin JWT claim but **no verified OTP session**.

Results:
- `private.is_admin_email_otp_verified()` returned false.
- The Admin without OTP saw zero rows for all six protected data areas, including the synthetic participant's records.
- `admin_list_students()` rejected the request.
- `get_admin_questions()` rejected the request.
- INSERT attempts into `questions` and `learning_materials` were rejected by RLS.
- A separate synthetic non-admin identity was rejected by both `admin_list_students()` and `get_admin_questions()`.
- All test identities and records were inserted inside transactions and rolled back. A post-test read-only check confirmed zero test users, attempts, questions, materials, payment orders, or subscriptions persisted.

### Evidence boundary
This verifies negative authorization and populated-row RLS behavior on Staging under synthetic JWT claims. It does not prove positive access after a real email OTP, email delivery, expiry/replay/rate-limit/revocation over HTTP, browser route/operation behavior, or production parity. Website Admin remains NO-GO until live OTP positive/negative E2E and full CRUD are verified; Production remains unchanged.


## 16. Staging OTP backend state-machine and verified-session policy tests — PASS (3 January 2027)

Two additional transaction-scoped Staging tests validated the OTP database enforcement layer with synthetic identities and non-secret test hashes.

### Verified-session helper and Admin positive/expiry path
- A synthetic Admin with a matching, unexpired `admin_verified_sessions` row and matching JWT `session_id` claim passed `private.is_admin_email_otp_verified()`.
- That verified synthetic session could read the six protected test rows (profiles, attempts, questions, materials, payment orders, subscriptions).
- `admin_list_students()` and `get_admin_questions()` returned the expected synthetic participant/question records.
- A separate Admin with an expired session row was rejected by the helper.
- This is a manually seeded DB session row, not proof of email delivery or real OTP verification.

### OTP challenge RPC state machine
- Wrong-attempt increments returned 1, 2, 3, 4, 5; the sixth attempt was blocked.
- Creating a new challenge invalidated the previous outstanding challenge.
- A wrong hash did not consume a challenge.
- A valid synthetic hash consumed a challenge once; replay returned no row.
- An expired challenge could not be consumed and was marked consumed.
- The sixth challenge within the rolling 15-minute window was rejected with the rate-limit condition.
- All tests ran as `service_role` inside a transaction and were rolled back. A follow-up query confirmed zero synthetic users, OTP challenges, or verified sessions persisted.

### Evidence boundary
These tests establish the Staging database OTP helper/challenge state machine and positive/negative RLS path under synthetic claims. They do not prove live Edge Function email delivery, valid OTP received in a mailbox, resend cooldown via HTTP, Edge Function rate-limit behavior, HTTP session revocation, or browser Admin journey. Website Admin remains NO-GO pending live email/OTP E2E and full CRUD; Production remains unchanged.
