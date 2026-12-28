# Admin Operations SOP — Draft

**Status:** Draft for Website Admin and APK Admin owner review  
**Applies to:** Sukses CPNS admin operations across Website Admin and APK Admin  
**System of record:** Supabase  
**Last prepared:** 28 December 2026

## 1. Purpose and operating rules

This SOP defines safe routine handling of admin access and operational data. It is not a substitute for the approved production runbook. Use only the authorized admin account and the approved environment.

Non-negotiable:
- Use the same approved Supabase Auth identity and shared backend authorization policy across Website Admin and APK Admin.
- Admin role alone must not be treated as proof of OTP verification.
- Never bypass OTP, share accounts, or use another person's session.
- Never request or disclose passwords, OTPs, API keys, service-role keys, OTP pepper, or signing keys in chat, tickets, logs, or screenshots.
- Use synthetic records in Staging. Production access is limited to explicitly authorized operators.
- Do not run manual SQL, migrations, bulk edits, exports, or destructive actions without the approved change/review process.

## 2. Access and sign-in

1. Open the approved admin web/app distribution supplied by the project owner.
2. Sign in using the operator's own Supabase Auth account.
3. Complete the approved email OTP verification flow.
4. Continue only when the application confirms the OTP-backed admin session is verified.
5. If OTP is missing, expired, rejected, replayed, rate-limited, or delivery fails, stop. Do not retry through a bypass or ask another admin to share a code.
6. If the app exposes an unexpected screen or authorization error, capture non-sensitive diagnostics (time, environment, app version, request/correlation ID) and escalate.

**Current release caveat:** Production OTP readiness is not accepted by the Master release gate. This SOP does not assert that Production OTP is active. Use Staging for acceptance testing until written GO approval exists.

## 3. Routine data operations

### Participants
- Search only for a legitimate operational purpose.
- View the minimum participant information needed.
- Verify the target identity before any status change.
- Record the reason and ticket/reference for privileged changes.
- Do not export or share personal data outside approved channels.

### Questions and answer keys
- Create or edit content only through the approved admin UI/API.
- Confirm category, difficulty, answer key, explanation, source/reference, and publication status.
- Require editorial/academic review before publication.
- Do not expose answer keys, explanations, or scoring metadata to participant clients before the authorized review state.

### Learning materials
- Confirm title, category, entitlement/package visibility, publication status, and source rights.
- Preview as a participant using a synthetic test account before publishing.
- Unpublish or correct inaccurate material through the approved workflow; preserve an audit trail.

### Reports and transactions
- Access only reports needed for the assigned role.
- Do not change payment state manually based solely on screenshots or user statements.
- Reconcile with the authoritative payment/provider event and approved support process.
- Never disclose provider payloads, secrets, or unnecessary personal data.

## 4. Logout and incident handling

- Use the application's logout action; do not merely close the browser/app.
- If a device is lost, a session appears compromised, or OTP may be exposed, immediately notify the designated security owner through the approved incident channel and request session revocation.
- Preserve timestamps and non-sensitive evidence.
- Do not delete logs, edit database rows directly, or attempt ad hoc remediation.
- Security incidents are P0 until triaged.

## 5. Change and production controls

Before any Production operation:
1. Link the approved GitHub PR/issue and change record.
2. Confirm Staging validation and current-head CI.
3. Review blast radius, data impact, rollback and backup/restore plan.
4. Obtain explicit Master Chat approval and required owner approval.
5. Use the approved deployment/migration path.
6. Verify post-change health and record evidence.

Never:
- Merge a Draft PR because a preview is READY.
- Apply Staging SQL to Production without independent review.
- change RLS, grants, RPCs, Edge Functions, OTP configuration or auth contracts ad hoc.
- perform destructive operations to “fix” a support ticket.

## 6. Minimum audit record

For each privileged operation, record:
- Date/time and environment.
- Operator identity (internal identifier only; no credentials).
- Ticket/change reference and reason.
- Resource/action and outcome.
- Relevant request/correlation ID.
- Reviewer/approver where required.

Do not store OTP values, tokens, passwords, or secrets in the audit record.

## 7. Escalation

| Severity | Example | Response |
|---|---|---|
| P0 | OTP bypass, unauthorized admin access, suspected data exposure, Production integrity incident | Stop operation; notify security owner and Master immediately |
| P1 | Admin workflow unavailable, incorrect participant/question data, repeated OTP delivery failure | Open incident; preserve evidence; use approved workaround only |
| P2 | Non-critical UI/reporting issue | Create tracked issue with reproduction steps |
| P3 | Documentation/usability improvement | Add to backlog |

## 8. Owner review required before publication

- Confirm exact admin URL/app distribution and supported versions.
- Confirm actual OTP screens, expiry, resend cooldown, and recovery process.
- Confirm operator roles and approval matrix.
- Confirm approved incident channel and on-call contacts.
- Confirm audit log location and retention policy.
- Confirm whether any production operation is currently authorized.

Until those items are confirmed, this document remains a draft and must not be represented as the live Production runbook.
