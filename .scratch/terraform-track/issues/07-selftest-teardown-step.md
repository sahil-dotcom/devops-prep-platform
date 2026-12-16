# 07: Self-test proves teardown leaves nothing

**What to build:** Claude (as author) cannot verify a Terraform Lab that leaks AWS resources.

Source: [the Terraform Track spec](../spec.md), "Self-test (additions)", story 15.

**Blocked by:** 06

**Status:** ready-for-agent

- [ ] Without configured AWS credentials, Terraform Labs are skipped with a message, not failed
- [ ] Each run uses a fresh AttemptId `selftest-<random>`
- [ ] Step 7, after step 5: run `teardown.sh`; it must exit 0. Then `GetResources` for that AttemptId must return nothing within a 15 s retry window. Failing step 7 fails the Lab. The lookup is a function the CLI takes as an option
- [ ] The content hash also covers `teardown.sh`, `tracks/terraform/sandbox/` and `tracks/terraform/sweep.sh`
- [ ] Tests: a fixture Lab whose teardown leaves a marker that the fake lookup finds is rejected; a Lab whose teardown exits non-zero is rejected; editing the sandbox Dockerfile makes a verified Terraform fixture Lab stale
- [ ] `tf-first-bucket` passes self-test, with its `selftest.json` written
