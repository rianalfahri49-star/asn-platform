# Sukses CPNS — Copilot Instructions

Follow these repository-wide standards for all changes.

- Read `AGENTS.md`, `docs/project-governance/MASTER-SKILL-SUKSES-CPNS.md`, `docs/project-governance/MASTER-COORDINATION-PLAN.md`, and the latest GitHub Issue #6 before work.
- Respect four product workstreams: Website User, Website Admin, APK User, APK Admin. Master Chat owns cross-product architecture, shared contracts, integration, audit, and GO/NO-GO.
- Supabase is the single source of truth. Do not create duplicate auth, APIs, tables, or backend services.
- Shared schema, migrations, RLS, grants, RPC, auth, API contracts, and shared types require explicit Master approval.
- Use feature branches and PRs. Never commit directly to `main`.
- Keep STAGING and PRODUCTION separate. Do not run production migrations or deploy auth/security changes without explicit approval and staging proof.
- Never expose secrets, OTPs, passwords, tokens, service-role keys, OTP peppers, or signing keys.
- Use enterprise/professional UX with a consistent blue design system across web and Android.
- Test relevant lint, type-check, unit/integration/E2E, build, and negative authorization cases.
- Report exact branch/commit, changed files, test results, evidence, risks, and blockers. A READY preview is not acceptance.
- Follow the latest explicit Master decision in GitHub Issue #6 when instructions conflict.
