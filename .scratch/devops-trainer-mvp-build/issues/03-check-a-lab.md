# 03: Check a Lab and pass it

**What to build:** The Learner presses Check and sees each criterion pass or fail with its message; when all pass, the Attempt is Passed. `docker-shrink-image` becomes the first real Lab, converted from the sandbox prototype to the contract.

Source: [the MVP spec](../../devops-trainer-mvp/spec.md).

**Blocked by:** 02 (Start an Attempt with a live terminal)

**Status:** done

- [x] `check.sh` is streamed into `/run/lab/`, run as root in `/lab`, and deleted afterwards
- [x] Each stdout line is parsed into the shared result shape `{id, title, pass, message?, file?, line?}` (from the lifecycle ticket); the Lab passes when every criterion passes
- [x] No lines, malformed lines, or a timeout (180 s by default, or `checkTimeoutSeconds`) is a check error, shown apart from a fail and not counted
- [x] stderr is shown in a collapsible `<details>` log
- [x] Passed is stored on the Attempt; the header shows Passed
- [x] `docker-shrink-image` exists as real content: `lab.yaml`, `lab.md`, a starting Go program and Dockerfile, `setup.sh` (which pulls its base images from the mirror), and a contract-shaped `check.sh` (the prototype printed `criterion`, which must become `id` and `title`)
- [x] API tests with fixture Labs cover: pass, fail, check error from no output, and check error from a timeout

## Comments

### 2026-12-13: done

- **API**: `POST /api/attempts/:id/check` waits for the check and returns `{attempt, results, checkError?, log}`. It returns 404 for an unknown Attempt and 409 when the Attempt is Starting or its sandbox is not running. Only Active moves to Passed (with `ended_at`); a later failing check never undoes Passed.
- **Parsing** is `parseCheck` in the attempts module: blank lines are skipped, and every other line must be a `Result` (ajv, `additionalProperties: false`, so the prototype's `criterion` key is rejected). One malformed line makes the whole run a check error. A non-zero exit from `check.sh` with valid lines is a normal result, not an error.
- **The loader now requires `check.sh`**, like `setup.sh`; a Lab without it is hidden.
- **Timeout**: the same BusyBox `timeout` as setup (exit 143). Measured: a child process still running does not hold the exec open, so a 1 s timeout returns in about 4 s.
- **`docker-shrink-image`, measured end to end** (the Solution written in by hand, not by self-test): setup 47 s (pulls `golang:1.23-alpine` and `alpine:3.20`); untouched check 61 s, fails only `under-30mb` at 412 MB; multi-stage `alpine` Solution 44 s, passes at 15.5 MB, and the Attempt is Passed. A broken build fails all three ids (the same ids every run, for self-test) with the build log tail on stderr.
- **No Solution folder yet**: the spec doesn't name it. The Solution I used is the prototype's `solution.Dockerfile`; the Give up and self-test tickets should add it.
- **Web**: the header shows the Attempt state and the Check button; results show pass or fail, message, and file:line. A check error is shown on its own line. The `api()` helper now reads the server's `{error}` field (it read `message`, so errors showed only as the status text).
- **Known gap**: reopening a Lab after Passed starts a new Attempt, and the old sandbox stays until restart. "One sandbox at a time" belongs to the leave-and-return ticket.
- The suite is 10 tests and takes about 75 s (it was 45 s).

### 2026-12-13: seen in a browser

- Tested in Obscura on a separate instance (port 3301), which needed `--allow-private-network`. `docker-shrink-image`: the header showed Active, then Passed; the 412 MB fail showed its message and file; the Solution passed at 15.5 MB; a later broken build showed three fails and the stderr log, closed by default, while the header stayed Passed. `fixture-check-silent`: the check error showed as its own alert, with no result rows and the stderr log.
- **Fixed**: after a Check request failed, the page still showed the previous run's results under the error. A new Check now clears them.
- **Obscura limits, not app bugs**: its fetch gives up at about 30 s, so the 47 s setup and the first (uncached) checks showed "operation timed out" in the browser while the server finished the work. Its WebSocket opens but never delivers frames, so the terminal could not be tested there; the same endpoint works from Node's WebSocket client. A real browser has neither limit, but long checks do depend on the HTTP request staying open, as the spec chose.
