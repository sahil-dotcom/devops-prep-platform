# 04: AWS credentials in the sandbox

**What to build:** In a Terraform Attempt, `terraform` and `aws` just work in the terminal for as long as the Learner works. The credentials are short-lived Lab-role credentials, and a wrong account is refused.

Source: [the Terraform Track spec](../spec.md), "Credentials", stories 3, 4, 6 and 7.

**Blocked by:** 03

**Status:** ready-for-agent

- [ ] The app container mounts the host `~/.aws` read-only; the backend reads `AWS_PROFILE` and the `TFTRACK_*` keys from `.env`
- [ ] AssumeRole is a function the app takes as an option, with the real one built on `@aws-sdk/client-sts` and `@aws-sdk/credential-providers` (the only new dependencies). Session name `attempt-<AttemptId>`, 3600 s
- [ ] Before use, `GetCallerIdentity` with the assumed credentials must return `TFTRACK_ACCOUNT_ID`; otherwise the Attempt is refused with a message naming the expected account (story 3)
- [ ] An expired base sign-in gives "run `aws sso login --profile <name>`", not a setup failure (story 4)
- [ ] The credentials file `/root/.aws/credentials` (mode 600) is written before setup, Check and teardown, and every 45 min while the sandbox exists. It is never an editor file or part of a saved copy
- [ ] Every exec (terminal, setup, check, teardown) gets `AWS_REGION`, `TF_VAR_attempt`, `TF_VAR_account_id`, `TF_VAR_state_bucket`, `TF_AWS_DEFAULT_TAGS_Track=terraform` and `TF_AWS_DEFAULT_TAGS_AttemptId`; scripts also get `TF_IN_AUTOMATION=1`
- [ ] AttemptId is `<install id>-<attempt row id>`, with the install id a random value stored in SQLite when the file is created
- [ ] The Terraform Track page says it needs internet and the AWS sandbox account (story 5)
- [ ] Tests, with a fake AssumeRole: the file appears with mode 600 and changes on refresh; a wrong account id refuses the Attempt; the expired sign-in message; the environment is visible in the terminal; deleting the SQLite file yields a new install id
- [ ] Settle **[unverified]**: whether the SDK refreshes an SSO session through the read-only mount. If not, mount a writable `~/.aws/sso/cache` volume and note it in the README
- [ ] After ticket 02: a terminal in a Terraform sandbox runs `aws sts get-caller-identity` and shows the Lab role
