# Execution Log — Batch 02 (3 January 2027)

Repository: `rianalfahri49-star/asn-platform`  
Coordinator: Master Chat / MAEOS Phase 1 pilot  
Checkpoint: `docs/project-governance/EXECUTION-CHECKPOINT-2027-01-03.md`  
Coordination PR: #19  
Safety: no Production data, schema, RLS, GRANT/REVOKE, Auth settings, secrets, Edge Functions, or deployments were changed. No PR was merged.

## 1. Fresh GitHub audit

- Default branch `main` remains at `d5644a4ce67794c2d0b8c6a7384c54b0a68ae462`.
- GitHub branch protection for `main` is disabled; no required status checks are configured.
- Issue #6 remains OPEN.
- PR #4 Website Admin: OPEN / DRAFT / UNMERGED; head `b6440d68db5883918ba6563a3fe09101b7761a2c`; Admin Web CI #53266148557 SUCCESS, 14 Playwright tests; the tests use placeholder Supabase values and are mocked client-flow coverage, not live Auth/OTP/RLS. Preview was READY for this head.
- PR #7 Website User: OPEN / DRAFT / UNMERGED; head advanced in this batch to `eae98f7c21e963555af42ce711925b27e5d55a88` after the SQL regression assertion correction below. GitHub Actions run #53331452449 was IN_PROGRESS at the last check (browser-e2e and quality jobs); no pass is claimed yet. Vercel Preview for this commit was QUEUED at the last check.
- PR #8 security base: OPEN / DRAFT; mergeable=false; head `11245c6e617af050383f9933ad86694790845adb`.
- PR #15 Admin OTP RPC guard: OPEN / DRAFT; branch diverged from current PR #4 (5 ahead / 6 behind in the comparison).
- PR #18 CAT 100-minute cap: OPEN / DRAFT; branch diverged from updated PR #7 (9 ahead / 9 behind in the comparison). Do not assume the PR #18 migration is already included in PR #7.
- PR #20 Production grants / Admin OTP RLS candidate: OPEN / DRAFT; head `c3c992058050c7085a6114a75b8f3d3afb6bc4af`; branch diverged from current PR #8 (17 ahead / 2 behind in the comparison).
- PR #21 question-bank repetition gate: OPEN / DRAFT; latest known strict gate run #53265778229 SUCCESS (800 questions, zero structural/repetition errors and zero warnings; not academic certification).
- PR #19 remains OPEN / DRAFT and is the documentation coordination path.

## 2. Staging SQL regression batch

The following read-only regression scripts were fetched from their exact PR branches and executed against Supabase Staging `dnlrktjcgkpowzbmntss`. Each completed without SQL exception (the SQL tool returned an empty result set for successful DO-block assertions):

- PR #20 `remaining_client_privileges_regression.sql`.
- PR #20 `production_client_write_privilege_regression.sql`.
- PR #20 `admin_otp_rls_policy_regression.sql`.
- PR #7 `submit_exam_attempt_regression.sql`.
- PR #18 `exam_sessions_100_minute_regression.sql`.
- PR #7 `exam_sessions_regression.sql` after the correction described below.

### CAT regression assertion defect found and fixed

The initial execution of `exam_sessions_regression.sql` failed on the `get_exam_review` ownership assertion. A read-only inspection of the live function definition showed that it does include both predicates:
- `ea.id = p_attempt_id`
- `ea.user_id = v_user_id`

The assertion normalized whitespace in the SQL function definition but compared one predicate against a string that still contained spaces. The same brittle comparison pattern existed for `save_exam_session` and `submit_exam_session`.

Corrected `supabase/sql/exam_sessions_regression.sql` on PR #7 to normalize the function definition with PostgreSQL `[[:space:]]+` and compare whitespace-free predicate strings. The updated committed script was fetched again from GitHub and re-executed on Staging; it completed without SQL exception. This is a test-harness correction, not a database function change. No database objects or rows were modified.

Latest PR #7 head after the correction: `eae98f7c21e963555af42ce711925b27e5d55a88`. CI run #53331452449 was still in progress at the time of this log.

Important limit: these are static/catalog/function-definition checks. They do not prove live authenticated two-participant isolation, browser autosave/recovery, concurrent submit, or real Auth.

## 3. Production security revalidation — read-only

A fresh catalog query confirmed:

- Client table-level grants remain broad on application tables, including anon and authenticated write/maintenance privileges on several tables.
- Six Admin RLS policies remain role-only and do not call `private.is_admin_email_otp_verified()`.
- Production default ACL entries for both `postgres` and `supabase_admin` still include broad client grants for future public tables/functions/sequences.
- Security Advisor warning findings include one anon-callable SECURITY DEFINER `public.get_leaderboard()`, five authenticated-callable SECURITY DEFINER functions, and leaked-password protection disabled.
- Performance Advisor reports six multiple-permissive-policy warnings.

The PR #20 candidate migrations were inspected. They revoke current client privileges, constrain selected direct writes, set empty search_path on the listed Production SECURITY DEFINER functions, and OTP-gate six Admin RLS policies. These are candidate migrations only. They do not harden the `supabase_admin` default ACL entries; the PR #8 default-privilege candidate scopes changes to `postgres` and explicitly leaves platform-managed `supabase_admin` defaults untouched. Whether that remaining default ACL is in the application migration execution path requires owner/role verification and must not be guessed.

No Production changes were made. PR #8/#15/#20 remain draft candidates and require dependency reconciliation, full review, explicit Master approval, backup/rollback plan, and release gate before Production use.

## 4. Supabase Staging / advisors

Both Production and Staging remain ACTIVE_HEALTHY.

- Staging default ACL for `postgres` no longer shows anon/authenticated default table/function/sequence grants; however `supabase_admin` default ACL entries remain broad.
- Staging Security Advisor still reports an anon-callable public leaderboard SECURITY DEFINER and authenticated-callable SECURITY DEFINER RPCs. These must be reviewed per-function; do not mass-revoke intentional RPCs.
- Staging Performance Advisor reports RLS initplan and multiple permissive policy warnings. These are tracked performance findings, not proof of a data leak.
- Staging `admin-email-otp` remains ACTIVE v2 with `verify_jwt=true`. This source inspection and catalog tests do not prove live email delivery, OTP expiry/replay, or positive Admin browser CRUD.

## 5. Release and workstream status

- Website User: PARTIALLY DONE / NO-GO. Static CAT regression now passes after test-harness correction; real Auth, A/B isolation, live CAT lifecycle and current CI/Preview result remain outstanding.
- Website Admin: PARTIALLY DONE / NO-GO. Mocked UI tests pass; live OTP, expiry, replay, revocation and CRUD with real staging identities remain outstanding.
- Supabase: PARTIALLY VERIFIED in Staging; Production security is NO-GO and unchanged.
- Content: structural/repetition gate PASS; academic/editorial/regulatory verification remains open.
- MAEOS Phase 1: PARTIALLY VERIFIED. Foundation archive and full operational Agent/Skill/Workflow Registry evidence remain unavailable.
- Android: PAUSED.
- Budget: no paid service, API key, TinyFish credit, or paid infrastructure was activated.

## 6. Next actions

1. Wait for and inspect PR #7 CI run #53331452449 and its exact job logs; inspect the corresponding Vercel Preview result.
2. Reconcile PR #7 and PR #18 dependency/branch divergence without blind rebase or force-push; preserve the approved 100-minute cap.
3. Reconcile PR #8, #15, and #20 dependency chain. Specifically verify migration owner roles and future-object default ACL coverage; do not alter Production.
4. Obtain safe synthetic staging identities and a test mailbox through an approved setup path, then run live Auth/CAT and Admin OTP/CRUD journeys. Never share credentials or OTP in chat.
5. Keep PR #4 and #7 DRAFT until functional acceptance and security gates are evidenced.
6. Continue MAEOS foundation recovery and operational validation when the archive is available.

## 7. Decision

**NO-GO** for Website User and Website Admin release.  
**NO Production rollout authorized or performed.**  
This log records only actions and evidence actually observed in this batch.


## 8. Post-batch CI and Preview completion

After the initial log entry:
- GitHub Actions run #53331452449 for PR #7 head `eae98f7c21e963555af42ce711925b27e5d55a88` completed SUCCESS. Both `quality` and `browser-e2e` jobs completed SUCCESS.
- Browser job #165162818899 log confirms production build succeeded and all 17 Playwright tests passed. The tests cover public participant routes at mobile/tablet/desktop widths, accessible login/password-recovery labels, guest sample-question flow, free package/no checkout, sitemap/robots, and safe registration redirect. They do not use real Supabase accounts or perform live CAT transactions.
- Vercel Preview deployment `dpl_2wRYYi4nGpTFoKeSV4p7WofeyqAd` for that exact head completed READY. Branch-scoped Preview `NEXT_PUBLIC_SUPABASE_URL` remains Staging `https://dnlrktjcgkpowzbmntss.supabase.co`; the encrypted anon key was not decrypted.
- PR #7 remains DRAFT/OPEN/UNMERGED and is 82 commits ahead / 6 behind main (diverged). Do not blindly rebase or merge.
- Read-only object-owner checks show the current application tables in both Production and Staging are owned by `postgres`; the SQL connector session is also `postgres`. `supabase_admin` default ACL entries remain broad, but it was not observed as owner of the checked application tables. Keep this as a residual platform-role default-ACL risk; do not assume it affects current migration execution without further evidence.

The final CI/Preview status closes the build/preview check for this PR #7 head only. It does not close real Auth, A/B isolation, live CAT lifecycle, concurrent submit, or recovery acceptance.


## 9. Final clarification — migration owner and run completion

- PR #7 GitHub Actions run #53331452449 is COMPLETED / SUCCESS: `quality` and `browser-e2e` both SUCCESS. The 17 passing Playwright tests are public-route/UI tests only, as detailed above.
- The matching Vercel Preview for the exact PR #7 head is READY.
- Read-only owner inspection confirms all checked application tables in Production and Staging are owned by `postgres`; the SQL connector's current and session user are also `postgres`. Therefore, the `postgres` default-privilege remediation candidate covers the observed owner of existing application tables and the current migration execution identity. Broad `supabase_admin` defaults remain a residual platform-role risk for objects created under that owner, but the checked application tables are not owned by `supabase_admin`.
- PR #7 is still 82 commits ahead / 6 behind `main`; the branch remains diverged. Keep it DRAFT until conflict-safe reconciliation and all live acceptance tests are completed.


## 10. Content bank and staging publication check

- PR #10 content/curriculum branch remains OPEN / DRAFT / NOT MERGED and is not mergeable; it is 86 commits ahead / 6 behind `main` (diverged). Do not merge or import this branch as-is.
- PR #21 strict content gate remains SUCCESS on run #53265778229: 800 Markdown records across TWK/TIU/TKP/SKB, zero structural errors, zero severe repeated option phrases, zero severe repeated explanations, zero quality warnings. This is automated structural/repetition coverage only.
- The editorial report records earlier repeated-option/explanation defects and their subsequent revisions. The current content branch still lacks independent subject-matter expert sign-off, authoritative source validation for each item, semantic duplicate review, and psychometric validation.
- Fresh read-only Staging query confirms only 110 published questions are currently in `public.questions`: TWK 30, TIU 35, TKP 45; no SKB category is present. The 800 Markdown records are not imported into Staging.
- The curriculum document explicitly states the current `questions.category` contract is limited to TWK/TIU/TKP; adding SKB requires an approved additive schema/RPC/UI contract and cross-client review. No schema/API/category change or content import was performed.

Content publication and SKB integration remain **NO-GO** pending academic review and Master-approved shared contract.


## 11. MAEOS Phase 1 operational audit

### Available foundation found

- Files Library search for `MAEOS_v0.1_foundation.zip`, Master Instructions, Agent Registry, Skill Library and Workflow Library did not find the foundation archive or complete module registries. The only relevant Library hit was the user's pasted autonomous execution command, not the MAEOS v0.1 foundation package.
- Main repository tree contains `AGENTS.md`, `MASTER-SKILL-SUKSES-CPNS.md`, `MASTER-COORDINATION-PLAN.md`, a GitHub Actions Codex Autopilot workflow, its automation policy tests, and the Autopilot operating guide.
- Main repository tree does not contain a dedicated Agent Registry, Skill Library, Workflow Library, or MAEOS execution-engine registry.

### Execution-engine findings

- The main-branch Codex Autopilot has a mandatory `OPENAI_API_KEY` preflight and uses the OpenAI Codex Action. This is a paid API path and is incompatible with the approved Rp0 constraint; it was not run or activated.
- PR #14 (`automation/copilot-free-parallel-pilot`) is the proposed Copilot Free alternative, OPEN / DRAFT / UNMERGED. It is manual-only, has two independent slots, least-privilege tool permissions, patch allowlists, and a fail-closed billing guard.
- Autopilot Policy Tests run #50994896847 completed SUCCESS; job #157433915818 log confirms **16/16 tests passed**, including allowlist, slot separation, no automatic schedule/PR trigger, no blanket CLI permissions, and fail-closed billing guard.
- No Copilot CLI end-to-end execution has been run. The workflow intentionally blocks AI execution unless the owner has verified both additional Copilot AI Credits and GitHub Actions budgets are US$0 and manually attested via repository variables. Billing settings are not readable through the available connector. No variables were changed and no AI run was triggered.

### MAEOS decision

MAEOS Phase 1 remains **PARTIALLY VERIFIED / NOT OPERATIONAL**. Governance instructions exist and the automation policy regression is tested, but the foundation archive, full Agent/Skill/Workflow registries, actual Copilot execution, agent routing, durable runtime logs/recovery, and independent QA orchestration are not proven. Do not claim MAEOS is fully active.


## 12. Staging Admin OTP negative-path probe

A read-only transaction was run on Staging using a synthetic Admin JWT claim set (random test subject and session UUID) with no corresponding verified OTP session. The query switched to the `authenticated` database role, called `private.is_admin_email_otp_verified()`, and read the four Admin-sensitive tables; the transaction was rolled back.

Observed result:
- `admin_otp_verified = false`.
- `profiles_visible = 0`.
- `exam_attempts_visible = 0`.
- `payment_orders_visible = 0`.
- `subscriptions_visible = 0`.

Important limitation: a separate owner-level count showed all four Staging tables currently contain zero rows. Therefore the helper's fail-closed result is dynamically verified, but the zero-row visibility result is not a conclusive row-level denial test against populated records. No live email/OTP flow or positive verified-session test was performed.


## 13. Migration ledger comparison

Fresh Supabase migration-ledger reads confirm:
- Production: 19 recorded migrations; latest `20261205181758 production_privilege_remediation_20261206`.
- Staging: 33 recorded migrations; includes candidate/default-ACL and subsequent Staging-only migrations through `20270101113817 enforce_admin_otp_rls_policies`, including `20270101111420` and `20270101113010`.

This confirms the three PR #20 candidate migrations are represented in the Staging ledger, while they are not present in the Production ledger. Staging regression results therefore validate the staged candidate state, not the live Production state. No migration was applied by this execution batch.


## 14. Staging OTP backend static authorization review

Read-only catalog/function review of Staging `admin-email-otp` v2 and its three OTP RPCs confirmed:
- `admin_create_email_otp_challenge`, `admin_increment_email_otp_attempt`, and `admin_consume_email_otp_challenge` are SECURITY DEFINER with empty `search_path`.
- All three OTP RPCs deny EXECUTE to `anon` and `authenticated`, and grant EXECUTE to `service_role` only.
- Challenge creation serializes per user with an advisory transaction lock, applies a five-per-15-minute limit and 60-second cooldown, consumes outstanding unconsumed challenges, and sets a five-minute expiry.
- Wrong-attempt increments and challenge consumption lock rows and recheck expiry using `clock_timestamp()`; challenge consumption also binds challenge ID, user ID, session ID, hash, attempt count, and consumed state.
- Both OTP tables have RLS enabled; anon/authenticated have no SELECT privilege; service_role has SELECT.

This is source/catalog evidence only. No live email delivery, OTP expiry/replay HTTP flow, positive Admin session, or end-to-end logout was executed.


## 15. Admin RPC OTP authorization — Production vs Staging

Fresh Production catalog assertions:
- `public.admin_verified_sessions` does not exist in Production.
- Production `admin_list_students(text,integer,integer)` still contains the optional `to_regclass` OTP guard; because the OTP table is absent, that guard is bypassed.
- Production `get_admin_questions()` does not contain `private.is_admin_email_otp_verified()`.

This is a confirmed P0 Admin authorization gap: both SECURITY DEFINER RPCs are not protected by a mandatory verified OTP session in Production (role checks alone are insufficient).

The corresponding PR #15 regression scripts were fetched from `fix/admin-list-students-otp-gate` and executed on Staging:
- `admin_list_students_otp_regression.sql`: completed without SQL exception.
- `get_admin_questions_otp_regression.sql`: completed without SQL exception.

Staging has the OTP infrastructure and candidate RPC migrations recorded in its migration ledger; Production does not. PR #15 remains DRAFT and diverged 5 ahead / 6 behind its Website Admin base. It must be reconciled with the OTP infrastructure dependency and reviewed before any Production rollout. No Production changes were made.


## Batch 01 — release-readiness re-audit (3 January 2027)

Live audit refreshed PR heads, branch comparisons, exact-head Actions runs, Vercel deployments, Supabase migration ledgers, effective table privileges, default ACLs, Admin RLS policies, Edge Function inventory, and Security/Performance/Health Advisors.

### Verified exact-head outcomes
- Website User PR #7 head `eae98f7c21e963555af42ce711925b27e5d55a88`: run #53331452449 SUCCESS (quality + browser-e2e; 17 public-route/UI Playwright tests). Exact-SHA Vercel Preview READY (deployment `dpl_2wRYYi4nGpTFoKeSV4p7WofeyqAd`). No live Supabase Auth/CAT transaction proof.
- Website Admin PR #4 head `b6440d68db5883918ba6563a3fe09101b7761a2c`: run #53266148557 SUCCESS (lint/typecheck/build + 14 mocked route/OTP tests). Exact-SHA Vercel Preview READY (deployment `dpl_GjHKSeqDMTz6tMjbQbKS4Y4KWyCD`). No live OTP/CRUD proof.
- PR #18 CI #52874335322 SUCCESS; PR #21 content audit #53265778229 SUCCESS. PR #15 and #20 exact-head workflow lookups show Admin Flutter APK SUCCESS only; those runs do not validate SQL security changes. PR #8 exact head has no workflow run.

### Current integration state
PR #4 is 62 ahead/19 behind main; PR #7 82 ahead/6 behind main; PR #8 74 ahead/41 behind PR #4; PR #15 5 ahead/6 behind PR #4; PR #18 9 ahead/9 behind PR #7; PR #20 17 ahead/2 behind PR #8; PR #21 6 ahead/8 behind its content base. No rebase/merge/force-push performed. Integration order must be reconciled before readiness.

### Fresh Production security evidence
- Production remains at 19 migrations; Staging at 33.
- Production has no OTP challenge/session tables and no Edge Function; Staging has OTP tables and active `admin-email-otp` v2.
- All six Production Admin RLS policies remain role-only; Staging counterparts are OTP-gated.
- Production seven-table privilege counts still show anon broad writes and authenticated broad direct writes; detailed counts and Staging comparison are in checkpoint section 13.
- Production `postgres` default ACL still gives anon/authenticated broad table DML/maintenance and function EXECUTE; Staging `postgres` defaults are narrowed. Both environments still expose broad `supabase_admin` default ACL entries. PR #20 intentionally scopes `postgres`; review platform-managed role/creation path rather than changing it blindly.
- Production Security Advisor: public leaderboard SECURITY DEFINER, five authenticated SECURITY DEFINER warnings, leaked-password protection disabled. Performance warnings tracked; Health Advisor empty.

### Decision
Website User NO-GO; Website Admin NO-GO; Production Security NO-GO; MAEOS Phase 1 PARTIALLY VERIFIED. No Production changes, merges, deployments, secret changes, billing changes, or persistent Staging data writes. Live synthetic user/OTP E2E remains blocked by lack of authorized mailbox/test identities and verified Staging sender/secret configuration. No completion claims beyond exact CI/Preview and read-only/static evidence.


## Batch 01 continuation — Staging synthetic participant/CAT integration (3 January 2027)

Executed transaction-scoped Staging integration checks using two synthetic Auth identity rows and JWT claims under `SET LOCAL ROLE authenticated`. All synthetic inserts were inside explicit transactions and rolled back.

- A saw only A's profile, attempt, and session; B saw only B's corresponding rows.
- Both identities recovered their own active session and read their own review row.
- Cross-user review, autosave, and submit probes were rejected in both directions.
- A separate read-only check after rollback confirmed zero synthetic user, attempt, or session rows persisted.
- A one-question CAT RPC lifecycle passed: start retry returned the same session; server deadline was 60 seconds; autosave persisted the snapshot; active-session recovery returned the saved snapshot; submit persisted an attempt and marked the session submitted; retry submit returned the same attempt ID.
- Evidence type: Staging DB/RPC integration under synthetic JWT claims. Not real Supabase Auth sign-in, HTTP/Browser E2E, email confirmation/password recovery, network retry, or concurrent parallel-client submit.
- Result: Website User database/RPC isolation and core CAT lifecycle evidence improved to PARTIALLY VERIFIED. Website User release gate remains NO-GO until actual Auth and browser/network E2E is proven. Production unchanged.

Checkpoint update commit: `c6f24907887ffbb4b14a8668655b055efc6e3eeb`.


## Batch 01 continuation — populated-data Admin OTP denial and non-admin tests (3 January 2027)

- Transaction-scoped Staging test created synthetic Admin + participant identities and private rows in profiles, exam_attempts, questions, learning_materials, payment_orders, and user_subscriptions.
- Admin JWT without verified OTP saw zero rows in all six protected data areas; `private.is_admin_email_otp_verified()` returned false.
- `admin_list_students()` and `get_admin_questions()` rejected the no-OTP Admin.
- Question and learning-material INSERT attempts were rejected by RLS.
- A separate synthetic non-admin identity was rejected by both Admin RPCs.
- Test data was rolled back; post-test check confirmed zero synthetic rows persisted across Auth users and tested application tables.
- Evidence: populated-data Staging negative authorization/RLS integration under synthetic JWT claims. Not live email OTP positive flow, HTTP/browser E2E, expiry/replay/rate-limit/revocation, full CRUD, or Production verification.
- Website Admin's negative authorization coverage is PARTIALLY VERIFIED; release remains NO-GO until live OTP positive/negative E2E and full CRUD pass.

Checkpoint update commit: `54a627c07553f98b40283bbbe890e466034e6ee2`.


## Batch 01 continuation — OTP state-machine and verified-session tests (3 January 2027)

- Synthetic Admin with a matching unexpired verified-session row and matching JWT session_id passed the OTP helper and read all six protected synthetic data rows.
- The same positive synthetic session could call `admin_list_students()` and `get_admin_questions()` for the expected synthetic records.
- A separate synthetic Admin with an expired verified-session row was rejected.
- OTP RPC state-machine test: attempt increments 1–5 succeeded and sixth was blocked; new challenge invalidated previous outstanding challenge; wrong hash rejected; valid challenge consumed exactly once; replay rejected; expired challenge rejected and marked consumed; sixth challenge in 15 minutes rate-limited.
- All synthetic users/challenges/sessions were created inside a transaction and rolled back. Follow-up read-only count found zero persistent synthetic rows.
- Evidence is Staging database/RPC only. It does not prove live email delivery, mailbox OTP, HTTP cooldown/rate-limit behavior, HTTP logout revocation, or browser Admin E2E. Website Admin remains NO-GO.

Checkpoint update commit: `b2701f7993a043adadf1635405a1199602652b16`.
