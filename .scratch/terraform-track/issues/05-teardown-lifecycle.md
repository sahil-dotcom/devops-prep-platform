# 05: Teardown in the Attempt lifecycle

**What to build:** A Terraform Attempt's AWS resources are destroyed when it is finished and left, and before setup reruns on Reset. The Learner is told when that fails.

Source: [the Terraform Track spec](../spec.md), "Lab folder and script contract", stories 10 and 11.

**Blocked by:** 04

**Status:** done

- [x] The loader requires `teardown.sh` for Labs in the `terraform` Track. A Lab without it is hidden, with the reason in the startup log
- [x] `teardown.sh` is streamed in and run like `setup.sh` (root, `/lab`, 180 s timeout), with the per-Attempt environment and fresh credentials
- [x] It runs before setup on Reset, and before the sandbox is destroyed when a Passed or Gave up Attempt is left or replaced by a new Attempt. It does not run when an Active Attempt is left
- [x] A failed teardown (non-zero exit or timeout) is recorded on the Attempt and shown with its log in the results column. It is also written to the log. It never changes Passed or Gave up
- [x] Tests, with fixture Labs whose `teardown.sh` is a tiny shell script: teardown runs on Reset; it runs on leaving a Passed and a Gave up Attempt, and on starting a new Attempt; it does not run on leaving an Active one; a failing teardown is shown and Passed stays Passed; a `terraform` Lab without `teardown.sh` is hidden

## Comments

**2026-12-17, implementation notes**

- **Loader:** `loadLab` in `server/content.ts` adds `teardown.sh` to the required files when the Track is `AWS_TRACK`. A Lab without it is hidden with `Lab hidden: terraform/<id>: teardown.sh is missing` in the startup log. The self-test fixture `st-terraform` got a no-op `teardown.sh`, so it still loads.
- **Running it:** `teardownLab(boxes, box, lab, env)` in `server/attempts.ts`, next to `setupLab`: `runScript` (streamed into `/run/lab`, root, `/lab`, 180 s), the script environment (`TF_IN_AUTOMATION=1`), and its log when it fails. It is exported for ticket 07's self-test step 7. Inside the attempts model, `teardown(id, lab, box)` first rewrites the credentials file (`refreshCredentials`). It does nothing for Labs outside the `terraform` Track.
- **When:** `reset` moves the Attempt to Starting (or keeps Passed), then runs teardown in the old sandbox, then `build`. `leaveOthers` runs teardown for a running Passed or Gave up sandbox before destroying it. That covers opening another Lab, Start a new Attempt (`startNew`), shutdown, and startup cleanup of a crash's sandboxes (`leaveAll`). Active sandboxes are only copied, as before. Give up keeps the sandbox, so teardown waits until the Attempt is left.
- **Failures:** migration 8 adds `attempts.teardown_log` (null when the last teardown succeeded or never ran). The view gives `teardownLog` only when it failed. A credentials refusal (expired sign-in) counts as a failure too, with its message as the log, and leaving goes on. Each failure is also a `warn` in the app log, with the AttemptId. State is never touched. The Lab page shows it open in the results column.
- **Known limits:** Reset with no running sandbox skips teardown (`shortcut:` comment in `reset`). In practice that does not happen: an Active Attempt always has a sandbox after opening, and a Passed one was torn down when it was left. When Start a new Attempt replaces a Gave up or Passed Attempt and teardown fails, the failure is recorded on the old Attempt (`GET /api/attempts/<id>`) and in the log. The new Attempt's page does not show it.
- **For ticket 08 (startup sweep):** `onReady` runs `leaveAll()` (which now tears down any crash-left Passed or Gave up sandboxes) and then `boxes.cleanup()`. The sweep should run after both. The sweep and the record work separately: `teardown_log` stays set until a later teardown of the same Attempt succeeds, and nothing reruns a failed teardown. The sweep is what removes those resources, because every Passed or Gave up Attempt counts as not Active. If ticket 08 wants to clear `teardown_log` after it deletes an Attempt's resources, it should set the column to null there.
- Tests in `server/aws.test.ts`, with fixture Labs `fixture-tf` (its `teardown.sh` prints the AttemptId, `TF_IN_AUTOMATION` and the access key it saw, and fails when `main.tf` contains `fail-teardown`), `fixture-tf-other` (something to leave to) and `fixture-tf-no-teardown` (hidden).
- Full `npm test` on 2026-12-17 (load average about 6): 51 of 52 passed. The one failure was the `setupTimeoutSeconds` test's 25 s wall-clock limit (its setup-log assertions passed). It passes when run alone. Ticket 04 saw the same thing. `server/aws.test.ts` and `server/content.test.ts` together: 11 of 11.

**2026-12-17, code review fixes**

- When Start a new Attempt replaces an Attempt whose teardown failed, the new Attempt's response now carries `replacedTeardownLog`, and the Lab page shows it ("Teardown of the previous Attempt failed"). It is not stored on the new Attempt, so it is gone after a reload; the old Attempt keeps its record (and the startup sweep clears it once it removes those resources).
- Added the two missing tests: teardown on leaving a Gave up Attempt, and on Start a new Attempt replacing a Passed one.
- `compose.yaml` sets `stop_grace_period: 4m`, so Docker does not kill the app during a shutdown teardown (180 s timeout).
