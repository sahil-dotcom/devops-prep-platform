# 10: Beginner Terraform Labs

**What to build:** The Learner can do the rest of the Beginner Labs from the syllabus, each verified by self-test.

Source: [the Terraform Track spec](../spec.md), syllabus; research Part 3, L2 and L3.

**Blocked by:** 07

**Status:** ready-for-agent

- [ ] `tf-fix-validate` (break-and-fix): `fmt -check` and `validate` pass; the plan creates exactly the queue and the table; nothing applied
- [ ] `tf-provider-pinning` (lab): constraint `~> 3.6`; the lock file has a 3.6.x version with hashes for both platforms; `init -lockfile=readonly` succeeds
- [ ] Each has instructions, ordered hints, a Solution folder, `solution.md` and `teardown.sh`; free-tier services only
- [ ] Each passes self-test, including step 7, and has its `selftest.json`; `checkTimeoutSeconds` set from the measured times
