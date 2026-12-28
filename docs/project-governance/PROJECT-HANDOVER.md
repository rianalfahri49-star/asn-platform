# Sukses CPNS — Project Handover

**Status:** Draft operational handover  
**Prepared:** 28 December 2026  
**Repository:** `rianalfahri49-star/asn-platform`

## 1. Purpose

This document provides the next operator with the project structure, decision boundaries, current evidence snapshot, known risks, and handover checklist. It is not a declaration that the platform is release-ready.

## 2. System architecture

- Next.js: website applications.
- Supabase: source of truth for data, authentication and shared backend.
- GitHub: source control, issues, pull requests and Actions.
- Vercel: web hosting and deployments.
- Android apps: participant and admin clients.

No alternate backend, database, or authentication system should be introduced without Master Chat approval.

## 3. Workstream ownership

| Workstream | Responsibility | Escalate to Master when |
|---|---|---|
| Master Chat | Architecture, priorities, shared contracts, audit, integration, release decision | Any cross-product dependency or Production change |
| Website User | Participant web experience | Auth, CAT, shared API/schema, access policy |
| Website Admin | Admin web and coordinated backend implementation | Migration, RPC, RLS, grants, OTP, shared API |
| APK User | Participant Android app | CAT session contract, shared auth/data model |
| APK Admin | Admin Android app | Shared OTP/auth contract and admin backend |

Each product team must report branch, commit, PR, changed files, CI logs, E2E evidence, preview, blockers, and next action.

## 4. Repository and governance references

- Master Skill: `docs/project-governance/MASTER-SKILL-SUKSES-CPNS.md`
- Coordination Plan: `docs/project-governance/MASTER-COORDINATION-PLAN.md`
- Team Charter: `docs/project-governance/MASTER-TEAM-CHARTER.md`
- Master checklist/backlog: GitHub Issue #6
- Stage 1 audit: `docs/project-governance/TAHAP-1-MASTER-AUDIT-2026-12-28.md`
- Admin SOP draft: `docs/project-governance/ADMIN-OPERATIONS-SOP.md`
- User guide draft: `docs/project-governance/USER-GUIDE-DRAFT.md`

## 5. Evidence snapshot at handover

- GitHub default branch: `main`; observed HEAD during this audit: `d5644a4ce67794c2d0b8c6a7384c54b0a68ae462`.
- Eight open PRs were returned by GitHub search: #1, #2, #4, #7, #8, #10, #14, #15. All were Draft/Open. Do not merge based only on preview READY.
- Linear returned eight active issues, SUK-1 through SUK-8, with P0/P1 work still open.
- Slack workspace discovery returned no workspace for the current connector.
- Weekly Master audit automation is enabled; last recorded run 7 Dec 2026; next run 4 Jan 2027 08:00 Asia/Jakarta.
- GitHub Codex Autopilot is a manually dispatched workflow, not a continuous worker.
- Production release decision remains NO-GO pending P0/P1 acceptance and explicit Master approval.

These are dated observations, not permanent facts. Refresh before acting.

## 6. Critical work to continue

### P0
1. Admin OTP: finish secure configuration, positive/negative E2E, all admin entry points, and controlled rollout evidence. Production remains blocked until accepted.
2. APK User CAT: migrate from local/client-controlled timing to the approved server-authoritative session contract; verify recovery, isolation, autosave and idempotent submission.
3. Preserve the existing backend contract and do not revoke legacy access until APK migration and acceptance are complete.

### P1
1. Complete effective grants/default privilege review and Staging regression for PR #8; Production changes require explicit approval.
2. Validate the 800-question bank academically and editorially; do not publish draft material as approved.
3. Complete OTP delivery and Admin E2E acceptance.
4. Complete Copilot pilot E2E and enforce the approved zero-spend/budget guard.

## 7. Safe operating sequence for a new operator

1. Read Master Skill, Coordination Plan, Team Charter and latest Issue #6 comments.
2. Refresh GitHub PR/issue state and Linear issue state.
3. Confirm the current branch, head SHA, owner and file scope before editing.
4. Read the relevant product contract and prior PR comments.
5. Work in an isolated branch; open a Draft PR with test evidence.
6. Run only Staging/synthetic tests unless an explicit approval authorizes more.
7. Report blockers and request Master review for shared contract/security/Production changes.
8. Do not merge, deploy, migrate, or alter Production based on this handover alone.

## 8. Secret handling

Never request or paste passwords, OTP values, access tokens, API keys, service-role keys, OTP peppers, signing keys, or environment secrets in chat, GitHub comments, issue bodies, logs, or documentation. Use the approved secret manager/dashboard and record only that configuration was verified.

## 9. Handover acceptance checklist

- [ ] Incoming operator has read all governance documents.
- [ ] Current PR/issue/Linear states refreshed.
- [ ] Workstream owner and file ownership confirmed.
- [ ] Current branch and commit SHA recorded.
- [ ] Current test/CI evidence linked.
- [ ] Staging and Production project references distinguished.
- [ ] P0/P1 blockers and approval requirements acknowledged.
- [ ] Admin SOP and User Guide reviewed by product owners.
- [ ] Monitoring, backup/restore, incident and rollback runbooks linked.
- [ ] Master Chat confirms handover acceptance.

Until all applicable items are checked with evidence, handover is **draft/in progress**.
