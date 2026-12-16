# 06: Reset, setup failure and Retry

**What to build:** The Learner can reset a messy sandbox within the same Attempt. A broken setup shows its log and a Retry button and never counts against them.

Source: [the MVP spec](../../devops-trainer-mvp/spec.md).

**Blocked by:** 03 (Check a Lab and pass it)

**Status:** done

- [x] Reset destroys and rebuilds the sandbox, reruns setup, and adds one to the Attempt's reset count; the Attempt stays the same
- [x] A setup that exits non-zero or times out (120 s by default, or `setupTimeoutSeconds`) keeps the Attempt in Starting; the results column shows the setup log; the header shows Retry setup
- [x] Retry rebuilds the sandbox and reruns setup; a setup failure is never recorded against the Learner
- [x] Header actions by state: Starting shows a spinner, Setup failed shows Retry setup, Active shows Reset, Give up and Check
- [x] API tests cover: reset increments the count and returns to a clean state, a failing setup and then a successful Retry, and a setup timeout

## Comments

### 2026-12-13: built and tested; done

- **API**: `POST /api/attempts/:id/reset` (Active only) and `POST /api/attempts/:id/retry` (Starting only). Any other state gets a 409. Both wait until the sandbox is rebuilt and setup has run, then return the Attempt. Both reuse `build()`: destroy, create, copy in the starting files, run setup.
  - Reset first moves the Attempt to Starting and adds one to `reset_count` (migration 3). Check and autosave are refused during the rebuild, and a reset whose setup fails ends in Setup failed, ready for Retry.
  - Retry changes no count. A setup failure is not stored at all; the Attempt just stays in Starting.
  - The Attempt view now has `resetCount`.
- **Web header**: Starting, Resetting and Retrying setup show a spinner. Setup failed shows Retry setup and the log in the results column. Active shows Reset and Check.
  - Reset asks with `confirm()` first, because it throws away the Learner's edits. The spec does not ask for this; ticket 07 may swap it for a `<dialog>` like Give up.
  - Before resetting, the editor saves any pending edit. Otherwise the edit saved as the editor closes could land in the new sandbox.
  - If the request fails, the page shows Setup failed with the error, because the server leaves the Attempt in Starting.
- **Left for 07**: the Give up button. 07 also needs to allow Reset when Passed; the route accepts Active only for now.
- **Tests** (14, about 182 s): fail then Retry after fixing `setup.sh` in a copy of the content (same Attempt, `resetCount` 0, 409s for Check, Reset and a second Retry); a setup timeout (new `fixture-setup-slow`, `setupTimeoutSeconds: 1`); Reset (same Attempt, new container, starting files back, setup reran, count stored as 2 after two resets).
- **Seen in Chrome** (Playwright, fixture content): spinner, then Setup failed with the log and Retry setup. After fixing setup, Retry gave Active with Reset and Check. A file messed up over the API came back clean after Reset, with `resetCount: 1`. No console errors.
