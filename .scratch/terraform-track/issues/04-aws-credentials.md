# 04: AWS credentials in the sandbox

**What to build:** In a Terraform Attempt, `terraform` and `aws` just work in the terminal for as long as the Learner works. The credentials are short-lived Lab-role credentials, and a wrong account is refused.

Source: [the Terraform Track spec](../spec.md), "Credentials", stories 3, 4, 6 and 7.

**Blocked by:** 03

**Status:** done

- [x] The app container mounts the host `~/.aws` read-only; the backend reads `AWS_PROFILE` and the `TFTRACK_*` keys from `.env`
- [x] AssumeRole is a function the app takes as an option, with the real one built on `@aws-sdk/client-sts` and `@aws-sdk/credential-providers` (the only new dependencies). Session name `attempt-<AttemptId>`, 3600 s
- [x] Before use, `GetCallerIdentity` with the assumed credentials must return `TFTRACK_ACCOUNT_ID`; otherwise the Attempt is refused with a message naming the expected account (story 3)
- [x] An expired base sign-in gives "run `aws sso login --profile <name>`", not a setup failure (story 4)
- [x] The credentials file `/root/.aws/credentials` (mode 600) is written before setup, Check and teardown, and every 45 min while the sandbox exists. It is never an editor file or part of a saved copy
- [x] Every exec (terminal, setup, check, teardown) gets `AWS_REGION`, `TF_VAR_attempt`, `TF_VAR_account_id`, `TF_VAR_state_bucket`, `TF_AWS_DEFAULT_TAGS_Track=terraform` and `TF_AWS_DEFAULT_TAGS_AttemptId`; scripts also get `TF_IN_AUTOMATION=1`
- [x] AttemptId is `<install id>-<attempt row id>`, with the install id a random value stored in SQLite when the file is created
- [x] The Terraform Track page says it needs internet and the AWS sandbox account (story 5)
- [x] Tests, with a fake AssumeRole: the file appears with mode 600 and changes on refresh; a wrong account id refuses the Attempt; the expired sign-in message; the environment is visible in the terminal; deleting the SQLite file yields a new install id
- [x] Settle **[unverified]**: whether the SDK refreshes an SSO session through the read-only mount. If not, mount a writable `~/.aws/sso/cache` volume and note it in the README
- [ ] After ticket 02: a terminal in a Terraform sandbox runs `aws sts get-caller-identity` and shows the Lab role

## Comments

**2026-12-16, implementation notes**

- **SSO refresh through a read-only mount: settled, from `@aws-sdk/token-providers` 3.1190 (`fromSso`).** The SDK refreshes an expiring Identity Center token (within 5 min of `expiresAt`) with the cached `refreshToken`, then tries to write the new token back to `~/.aws/sso/cache/<sha1>.json`. A failed write is swallowed (`catch (error) {}`), so the refresh works in memory only. The next time the base credentials are needed (they expire with the permission set's session, 1 h by default), the SDK re-reads the stale file and refreshes again from the old refresh token. Whether Identity Center keeps an old refresh token valid after it rotates is **[unverified]** (not stated in the SSO OIDC `CreateToken` docs). So we took the fallback: `compose.yaml` mounts `~/.aws` read-only and `~/.aws/sso/cache` writable on top of it. The README says so in step 6. It is a host bind mount, not a named volume, because the token comes from `aws sso login` on the host.
- **Refusals** (wrong account, expired or missing sign-in, AWS not configured) are a `Refused` error. The API answers 409 `{ error }`, and no sandbox starts: credentials come before `boxes.create`. The Attempt row stays in Starting, so opening the Lab again after `aws sso login` rebuilds it, as it does after a failed setup. On Check, the same refusal shows as the check error.
- **Expired sign-in detection:** any `CredentialsProviderError` or `TokenProviderError` from the SDK (the SSO provider's errors all say "run aws sso login") maps to the story 4 message, with the SDK's own message appended. Other AssumeRole failures (AccessDenied, network) say "Could not get AWS credentials for the Lab role: <message>".
- **Credentials file:** written with `umask 077` to a temp file and renamed, so a running `terraform` never reads half a file. One app-wide 45 min interval rewrites the file in every running Terraform sandbox. Check also rewrites it first. Teardown does not exist yet: ticket 05 should call the same refresh before `teardown.sh`.
- **Environment:** set as the exec `Env` of the terminal, `setup.sh`, `check.sh` (scripts add `TF_IN_AUTOMATION=1`), only for Labs in the `terraform` Track (`AWS_TRACK` in `server/aws.ts`). Self-test passes no environment yet. Ticket 07's self-test changes need it.
- **Install id:** migration 7 creates table `install` with one row, `lower(hex(randomblob(4)))` (8 hex characters, to keep bucket names under 63 characters). AttemptId is `<install id>-<attempt row id>`, and the session name is `attempt-<AttemptId>`.
- **.env:** `compose.yaml` passes `.env` with `env_file` (`required: false`). `npm start` and `npm run dev:server` use `node --env-file-if-exists=.env`. `server/main.ts` turns AWS on only when `AWS_PROFILE`, `TFTRACK_ACCOUNT_ID`, `TFTRACK_ROLE_ARN` and `TFTRACK_STATE_BUCKET` are all set.
- **Known limit:** if `~/.aws` does not exist when Compose starts, Docker creates it as root, which breaks `aws configure sso`. The README gives the `chown`. There is a `shortcut:` comment in `compose.yaml`.
- Tests: `server/aws.test.ts`, against the fixture Track `server/fixtures/aws/terraform/` (tiny shell scripts, no Terraform). They also check that `aws configure get aws_access_key_id` in the terminal reads the file, with no AWS call.
- Seen while testing: `aws configure list` in the sandbox takes about 85 s (14 s with `AWS_EC2_METADATA_DISABLED=true`), with almost no CPU, so it waits on a lookup it cannot reach. Real calls (`sts get-caller-identity`) find the credentials file before the instance metadata step, so they should not wait. Worth timing once in the post-02 check. If they do wait, add `AWS_EC2_METADATA_DISABLED=true` to the per-Attempt environment.
- Full `npm test` on 2026-12-16, with other worktrees' tests running (load average about 7): 45 of 47 passed. Both failures were timeouts. The AWS CLI took over 30 s to start in the terminal (now given 120 s). The existing `setupTimeoutSeconds` test went over its 25 s limit because creating the sandbox took longer than that. Both pass when run alone.
