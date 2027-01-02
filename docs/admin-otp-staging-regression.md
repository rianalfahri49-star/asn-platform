# Admin OTP — STAGING regression runbook

**Scope:** dedicated STAGING project only. Never run this procedure against Production.
**Purpose:** verify that OTP expiry is evaluated after database row-lock waits, not from a stale application timestamp.
**Prerequisites:** the migration `20261221120000_admin_otp_atomic_consume` has been applied to STAGING; the matching `admin-email-otp` Edge Function source from this branch has been deployed; use a disposable synthetic admin account and a disposable OTP challenge. Do not use a real administrator's active challenge.

## 1. Preflight

1. Confirm the Supabase dashboard project ref is the STAGING ref `dnlrktjcgkpowzbmntss`.
2. Confirm migration history contains `20261221120000`.
3. Confirm the deployed Edge Function source calls `admin_consume_email_otp_challenge` for action `verify` and that its deployed version is the expected version.
4. Confirm the test user is synthetic, has the trusted `app_metadata.role = admin` claim, and is not used by a human administrator.
5. Generate fresh UUIDs for the test user/session/challenge and retain them only in the local test worksheet. Never place access tokens, OTP values, peppers, API keys, or service-role keys in this document or GitHub.

## 2. Expiry while waiting for the challenge row lock

Use two independent SQL Editor sessions or two `psql` connections. Replace the UUID placeholders with a synthetic STAGING user ID and a fresh session UUID. Execute only in STAGING.

### Setup (one time, before Session A)

```sql
insert into public.admin_email_otp_challenges
  (id, user_id, session_id, code_hash, attempts, created_at, expires_at)
values
  ('<challenge-uuid>', '<synthetic-user-uuid>', '<session-uuid>',
   repeat('a', 64), 0, clock_timestamp(), clock_timestamp() + interval '3 seconds');
```

### Session A — hold the row lock past expiry

Start Session A immediately after setup:

```sql
begin;
select id
from public.admin_email_otp_challenges
where id = '<challenge-uuid>'
for update;
select pg_sleep(8);
commit;
```

### Session B — invoke consume while Session A holds the lock

Start this in Session B immediately after Session A has acquired the lock (while Session A is sleeping):

```sql
select *
from public.admin_consume_email_otp_challenge(
  '<challenge-uuid>',
  '<synthetic-user-uuid>',
  '<session-uuid>',
  repeat('a', 64),
  0
);
```

**Expected:** Session B waits for Session A, then returns **zero rows** because the challenge expired while waiting. It must not return a `consumed_at` success value. The function marks the expired challenge consumed.

Verify:

```sql
select expires_at <= clock_timestamp() as expired,
       consumed_at is not null as consumed,
       attempts
from public.admin_email_otp_challenges
where id = '<challenge-uuid>';
```

Expected: `expired = true`, `consumed = true`, `attempts = 0`.

## 3. Expiry while waiting on an invalid-attempt update

Create a second disposable challenge with a fresh ID and expiry three seconds in the future. Repeat the two-session lock procedure, but in Session B call:

```sql
select public.admin_increment_email_otp_attempt('<challenge-uuid>');
```

**Expected:** Session B returns NULL after the lock is released and the challenge has expired. The stored attempt count must remain unchanged. This verifies that lock contention cannot increment attempts on an expired challenge.

## 4. Positive-path single-use test

Create a third disposable challenge with an expiry at least two minutes in the future. Call `admin_consume_email_otp_challenge` once with the exact matching user, session, hash, and attempt count.

**Expected:** exactly one row containing `consumed_at`. Repeat the identical call.

**Expected on second call:** zero rows. This verifies one-time consumption.

## 5. End-to-end OTP acceptance

Using only the synthetic STAGING admin mailbox:

- [ ] Login with synthetic admin credentials.
- [ ] Receive the email OTP from the configured staging sender.
- [ ] Verify the correct OTP before five minutes; admin console opens.
- [ ] Verify an incorrect OTP; attempt counter increases by one.
- [ ] Verify after five failed attempts; request is rejected.
- [ ] Verify an expired OTP; request is rejected and no verified session is created.
- [ ] Request resend inside 60 seconds; request is rate-limited.
- [ ] Request resend after cooldown; a new OTP is sent and the prior challenge is consumed.
- [ ] Logout; the matching verified-session row is deleted and the challenge is consumed.
- [ ] Replay the old OTP/session; access remains denied.
- [ ] Login as a non-admin authenticated user; all admin RPCs and admin table operations remain denied.

## 6. Evidence to attach to the PR

Record only non-secret evidence:
- STAGING project ref and migration version.
- Edge Function deployed version and source parity commit.
- Test date/time (UTC), test case, expected result, actual result, and PASS/FAIL.
- Sanitized SQL output showing zero-row/NULL/single-row outcomes.
- Confirmation that no Production project was accessed or changed.

Never attach OTP values, passwords, JWTs, API keys, peppers, service-role keys, or full email contents. A green CI run alone does not satisfy this runbook.
