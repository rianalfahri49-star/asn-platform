# Sukses CPNS — Agent Instructions

Before making any change in this repository:

1. Read `docs/project-governance/MASTER-SKILL-SUKSES-CPNS.md`.
2. Read `docs/project-governance/MASTER-COORDINATION-PLAN.md`.
3. Read the latest state and instructions in GitHub Issue #6:
   https://github.com/rianalfahri49-star/asn-platform/issues/6
4. Inspect the current branch, open PRs, recent commits, and relevant tests before editing.
5. Respect workstream ownership: Master Chat coordinates; Website User, Website Admin, APK User, and APK Admin implement only their assigned scope.
6. Never change shared Supabase schema, migrations, RLS, grants, RPC, auth, API contracts, or shared types without explicit Master approval.
7. Never commit directly to `main`. Use a scoped branch and PR.
8. Never expose or request secrets, OTPs, passwords, access tokens, service-role keys, or signing keys.
9. Never run production database changes or deploy security/auth changes without explicit approval and staging evidence.
10. Report branch, commit, changed files, tests, logs, risks, and remaining work. Do not claim completion without evidence.

When instructions conflict, stop risky work and follow the latest explicit Master decision recorded in Issue #6. Do not infer that a preview being READY means the work is accepted or safe to merge.
