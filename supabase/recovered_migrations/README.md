# Recovered Supabase migration sources — audit archive only

These files preserve SQL source recovered from the production migration ledger or an existing Git branch. They are deliberately outside `supabase/migrations/` so Supabase CLI/deployment workflows do not replay them.

**Do not execute these files or move them into the active migration directory without a separate Master Chat decision.** The production database already records these migration versions as applied.

## Exact source recovered from `supabase_migrations.schema_migrations`

The following six records were read from the production migration ledger's `statements` array (one statement per record). The archive files contain that SQL statement text:

| Applied version | Ledger name | Archive file | Provenance |
|---|---|---|---|
| 20261117163408 | `harden_function_permissions` | `20261117163408_harden_function_permissions.sql` | Exact DB ledger statement |
| 20261119003144 | `secure_cat_exam_submission` | `20261119003144_secure_cat_exam_submission.sql` | Exact DB ledger statement |
| 20261119003331 | `validate_empty_cat_answer_payload` | `20261119003331_validate_empty_cat_answer_payload.sql` | Exact DB ledger statement |
| 20261119003556 | `protect_question_answer_keys` | `20261119003556_protect_question_answer_keys.sql` | Exact DB ledger statement |
| 20261119003612 | `limit_question_column_visibility` | `20261119003612_limit_question_column_visibility.sql` | Exact DB ledger statement |
| 20261119003651 | `hide_question_explanations_from_candidates` | `20261119003651_hide_question_explanations_from_candidates.sql` | Exact DB ledger statement |

The statements are preserved as historical evidence. Some are superseded by later migrations/functions; this archive is not a recommended forward migration.

## Additional source recovered from Git

| Applied DB version | Ledger name | Source file | Archive file |
|---|---|---|---|
| 20261122153349 | `admin_student_directory` | `feat/admin-mobile-flutter:supabase/migrations/202611220004_admin_student_directory.sql` | `20261122153349_admin_student_directory.sql` |

The original source file exists on the sibling branch. Its source filename timestamp differs from the production ledger version, so it is preserved as an archive only and is not added to the active migration directory.

## Why this archive is not executable

- The database ledger confirms these SQL statements were applied historically.
- Current production catalog state may include later modifications to the same functions and policies.
- Replaying the archived statements could regress security (for example, the historical OTP-less admin RPC and old `search_path` values).
- The active migration history must be reconciled with the recovered source and later changes before any deployment plan is prepared.
