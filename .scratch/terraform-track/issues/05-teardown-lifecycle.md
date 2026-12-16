# 05: Teardown in the Attempt lifecycle

**What to build:** A Terraform Attempt's AWS resources are destroyed when it is finished and left, and before setup reruns on Reset. The Learner is told when that fails.

Source: [the Terraform Track spec](../spec.md), "Lab folder and script contract", stories 10 and 11.

**Blocked by:** 04

**Status:** ready-for-agent

- [ ] The loader requires `teardown.sh` for Labs in the `terraform` Track. A Lab without it is hidden, with the reason in the startup log
- [ ] `teardown.sh` is streamed in and run like `setup.sh` (root, `/lab`, 180 s timeout), with the per-Attempt environment and fresh credentials
- [ ] It runs before setup on Reset, and before the sandbox is destroyed when a Passed or Gave up Attempt is left or replaced by a new Attempt. It does not run when an Active Attempt is left
- [ ] A failed teardown (non-zero exit or timeout) is recorded on the Attempt and shown with its log in the results column. It is also written to the log. It never changes Passed or Gave up
- [ ] Tests, with fixture Labs whose `teardown.sh` is a tiny shell script: teardown runs on Reset; it runs on leaving a Passed and a Gave up Attempt, and on starting a new Attempt; it does not run on leaving an Active one; a failing teardown is shown and Passed stays Passed; a `terraform` Lab without `teardown.sh` is hidden
