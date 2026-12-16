# 07: Hints, Give up and new Attempts

**What to build:** The Learner reveals hints one at a time, can give up after confirming, then compares their file with the Solution side by side and reads the check. After Passed or Gave up they can start a new Attempt.

Source: [the MVP spec](../../devops-trainer-mvp/spec.md).

**Blocked by:** 04 (Edit Lab files in the browser)

**Status:** done

- [x] Hints come from `lab.yaml` in order, one revealed at a time; each reveal is recorded on the Attempt
- [x] Give up is available while Active and asks for confirmation in a `<dialog>`
- [x] After Give up the Attempt is Gave up; `solution.md` is shown, and the editor area shows the Learner's file beside the Solution's file with the differences marked; `check.sh` can be read
- [x] After Passed or Gave up, the header offers Start a new Attempt (Gave up), or Reset and a Next up link (Passed); the sandbox stays until the Learner leaves or a new Attempt starts
- [x] Active time is recorded, with no limit; the header shows the Attempt number, resets, hints used and time
- [x] API tests cover: hint reveals are recorded in order, Give up ends the Attempt and exposes the Solution, a new Attempt only starts after Passed or Gave up

## Comments

### 2026-12-13: built and tested; done

- **Opening a Lab changed.** `POST /api/labs/:id/attempts` now shows the Lab's latest Attempt, whatever its state, and starts one only for a Lab never attempted.
  - Before, reloading after Passed quietly started a new Attempt; now it shows the Passed one.
  - A Passed or Gave up Attempt comes back as it is, with `sandbox: false` when its sandbox is gone. The page then hides the editor and terminal.
  - Starting and Active ones are rebuilt or resumed as before.
- **New Attempt**: `POST /api/labs/:id/attempts/new` gives a 409 unless the latest Attempt is Passed or Gave up. It destroys that Attempt's sandbox first, so only one runs.
- **Hints**: `POST /api/attempts/:id/hints` reveals the next one; Active only, and a 409 when none are left. `hints_used` (migration 4) counts them, and reveals always go in order, so the view's `hints` is the first N from `lab.yaml`.
- **Give up**: `POST /api/attempts/:id/give-up` (Active only) saves a copy of the files, sets Gave up and `ended_at`, and keeps the sandbox.
  - `GET /api/attempts/:id/solution` (Gave up only) returns `solution.md`, `check.sh`, and per editor file `{mine, solution}`. `mine` is the latest file copy. `solution` is `solution/<file>`, falling back to `files/<file>`: the folder name follows the self-test grilling (`solution/` overlay).
- **Reset after Passed**: Reset is now allowed while Passed; it rebuilds and the Attempt stays Passed.
- **Active time**: the page sends `POST /api/attempts/:id/active-time {seconds: 15}` every 15 s while visible and Active. The server adds it only while the Attempt is Active, into `active_seconds`. Up to 15 s per visit can go uncounted (a `shortcut:` comment).
- **Attempt view** gains `number` (nth Attempt of this Lab, derived), `activeSeconds`, `hints` and `sandbox`.
- **Next up**: `GET /api/next-up` is the first Lab with no Passed Attempt, in Level order and then load order. It is a stand-in (a `shortcut:` comment): ticket 10 must hide unverified Labs from it, and ticket 11 owns its order.
- **Web**:
  - Header by state: Active shows Reset, Give up and Check; Passed shows Reset and Next up; Gave up shows Start a new Attempt. It also shows "Attempt N", resets, hints and minutes.
  - Give up asks in a `<dialog>`; Keep trying has the focus. Hints are in the instructions panel with "Reveal a hint (N left)".
  - After Give up, the editor area is a Monaco `DiffEditor`, your file left and the Solution right. `useInlineViewWhenSpaceIsLimited: false` keeps it side by side in the narrow panel. The results column shows Solution notes and `check.sh` in `<details>`.
  - The diff models are kept on unmount (a `shortcut:` comment). Without that, the wrapper throws "TextModel got disposed before DiffEditorWidget model got reset" when a new Attempt starts.
- **Fixture**: `fixture-basic` gets a second hint, `solution/` (`hello.txt`, `solved`) and `solution.md`.
- **Tests** (17, about 242 s):
  - Hints in order with the count stored, a 409 when none are left, and a 409 once not Active.
  - Active time adds up, is refused over 60 s and is ignored after Give up.
  - Give up: the Solution appears beside the Learner's edit; reopening shows Gave up, not a new Attempt; `/new` gives a 409 while Active, then starts Attempt 2 and removes the old sandbox.
  - Passed: Reset stays Passed with a clean sandbox, Next up moves on, a new Attempt can start, and the pass still counts.
- **Seen in Chrome** (Playwright, fixture content): reveal a hint, the Give up dialog (cancel and confirm), the side-by-side diff with changes marked, Solution notes and the check, reload staying Gave up, Start a new Attempt (Attempt 3, no console errors after the fix), and Passed showing Reset and "Next up: Fixture: check prints nothing".
- **For ticket 08**: leaving should fold nothing for active time (the heartbeat does it). It should save a file copy and destroy the sandbox; on return, a Passed or Gave up Attempt shows `sandbox: false`.
