# 07: Self-test proves teardown leaves nothing

**What to build:** Claude (as author) cannot verify a Terraform Lab that leaks AWS resources.

Source: [the Terraform Track spec](../spec.md), "Self-test (additions)", story 15.

**Blocked by:** 06

**Status:** done

- [x] Without configured AWS credentials, Terraform Labs are skipped with a message, not failed
- [x] Each run uses a fresh AttemptId `selftest-<random>`
- [x] Step 7, after step 5: run `teardown.sh`; it must exit 0. Then `GetResources` for that AttemptId must return nothing within a 15 s retry window. Failing step 7 fails the Lab. The lookup is a function the CLI takes as an option
- [x] The content hash also covers `teardown.sh`, `tracks/terraform/sandbox/` and `tracks/terraform/sweep.sh`
- [x] Tests: a fixture Lab whose teardown leaves a marker that the fake lookup finds is rejected; a Lab whose teardown exits non-zero is rejected; editing the sandbox Dockerfile makes a verified Terraform fixture Lab stale
- [x] `tf-first-bucket` passes self-test, with its `selftest.json` written

## Comments

**2026-12-17, implementation notes**

- **Built:** `selfTest(boxes, contentDir, only, { aws, leftovers })` in `server/selftest.ts`. A Terraform Lab gets a fresh AttemptId `selftest-<8 hex>` (8 keeps `tf-first-bucket`'s bucket name at 63), Lab-role credentials for the session `attempt-<AttemptId>` (the app's `labCredentials`, so the same account check), the credentials file and `labEnv` in its sandbox for setup, Solution, Check and teardown. Step 7 runs `teardown.sh` in the same sandbox, then the lookup every 3 s until it finds nothing or 15 s pass. `leftovers` is the lookup (`getResources` by default: `aws resourcegroupstaggingapi get-resources --tag-filters Key=AttemptId,Values=<id>` in the sandbox with the Lab role, which ADR 0003 already allows). Step 7 also runs when steps 2 to 5 fail, so a failed run cleans up, and its result is reported beside the first failure.
- **Skipped:** when `labCredentials` refuses (no `.env` settings, or an expired sign-in, or the wrong account), the Lab is printed as `SKIP` with the message, writes no `selftest.json` (a verified Lab stays verified), and does not fail the exit code. Counting an expired sign-in as a skip is my call: it is not the Lab's fault.
- **Hash:** `contentHash` now also covers `tracks/terraform/sweep.sh`. `teardown.sh` (a Lab file) and `sandbox/` were already covered.
- Moved `main.ts`'s `.env` reader to `aws.ts` as `awsFromEnv`, used by the app and the CLI; `npm run selftest` now loads `.env`. `putCredentials` became the exported `writeCredentials`. README "Development" documents `npm run selftest`.
- **Deviation, a fix:** `tf-first-bucket` got a `solution.sh` (`terraform apply -auto-approve`): its Solution overlay is only `main.tf`, so without an apply steps 4 and 5 failed. Every later Terraform Lab needs the same.
- **tflint warnings (ticket 09's shortcut):** step 6 shows `terraform_required_version` and `terraform_required_providers` on `main.tf`. They do not block: step 6 is warnings only. Left as is; they are in `selftest.json`'s `warnings`.
- **Real run, 2026-12-17** (us-east-1, WSL2 host, Sysbox): `npm run selftest tf-first-bucket` PASS in 158 s end to end, `selftest.json` committed. A first run before `solution.sh` failed at step 4 in 62 s and left nothing. To prove the real lookup, a scratch copy with `teardown.sh` replaced by `true` failed step 7 with `teardown left arn:aws:s3:::tftrack-assets-selftest-0b0ecd84-ab7a-111122223333-us-east-1-an` (155 s); that bucket was deleted through the Lab role. After every run, `get-resources --tag-filters Key=Track,Values=terraform` returned nothing and no `tftrack-*` bucket was listed.
- **Tests:** fixtures `st-tf-leak` (teardown writes a marker the fake lookup reports) and `st-tf-teardown-fails`; the no-AWS skip; `st-terraform` now runs with a fake AWS and checks the AttemptId and session name; `verify.test.ts` checks that editing the sandbox Dockerfile, `sweep.sh` or `teardown.sh` makes a verified Terraform Lab stale.
