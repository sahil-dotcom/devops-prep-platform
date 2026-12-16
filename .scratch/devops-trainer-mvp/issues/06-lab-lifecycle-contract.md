# Grilling: Lab lifecycle and the check contract

Type: grilling
Status: resolved
Blocked by: 05

## Question

What is the lifecycle of one Lab attempt (start, setup, work, check, pass/give up, reset, abandon), and what exactly is the contract between the app and a Lab's `setup.sh`, `check.sh` and `lab.yaml`? Cover: what `check.sh` outputs (pass/fail plus per-criterion messages in the shared result shape), hints, time limits, what happens to a running sandbox when the Learner navigates away, and how editor files reach the sandbox.

## Answer

Settled with the Learner on 2026-12-12. **Attempt** was added to `GLOSSARY.md`. No ADR was written, because all of this is cheap to reverse.

**Lifecycle**
- An Attempt moves Starting → Active → Passed or Gave up. Reset rebuilds the sandbox and reruns setup inside the same Attempt, adding one to its reset count. A new Attempt starts only after Passed or Gave up.
- One sandbox lives at a time. Opening another Lab destroys the current sandbox, and that Attempt stays Active. Returning to an Active Attempt rebuilds the sandbox: copy in `files/` (and the Example App if `exampleApp: true`), run `setup.sh`, then restore the Learner's saved files. After Passed, the sandbox stays until the Learner leaves.
- Give up is available any time the Attempt is Active. It reveals `solution.md` and lets the Learner read `check.sh`. The Attempt ends as Gave up, and its sandbox stays for comparison until a new Attempt starts.
- Hints are an ordered list, revealed one at a time; each reveal is recorded on the Attempt. Elapsed active time is recorded, with no time limit.

**Files**
- The sandbox's `/lab` is the source of truth. The editor reads and saves through `docker exec` with a tar stream (`docker cp` fails under Sysbox; see the sandbox prototype ticket). Only the files in `editorFiles` appear in the editor. Copies are saved in SQLite at each Check and on leaving the Lab.
- The starting state comes from the Lab's `files/` folder, then an opt-in copy of `tracks/docker/example-app/` to `/lab/app`, then `setup.sh`.

**Script contract**
- `setup.sh` and `check.sh` are streamed into `/run/lab/` when needed, run as root with `/lab` as the working directory, and deleted afterwards. There is no stronger hiding, since there is a single Learner.
- `setup.sh` has 120 s by default. If it exits non-zero or times out, the Attempt stays in Starting, and the Learner sees the log and a Retry button that rebuilds the sandbox. It never counts against the Learner. Network access is through the mirror, and plain internet access is allowed for now.
- `check.sh` writes one JSON line per criterion to stdout, in the shared result shape `{id, title, pass, message?, file?, line?}`. The Lab passes when every criterion passes. No lines, or a timeout (180 s by default), is a **check error**: it is shown apart from a fail and doesn't count. stderr is shown as a collapsible log.

**`lab.yaml`** (instructions live in `lab.md`):
```yaml
id: docker-shrink-image
title: Shrink the image below 30 MB
track: docker
level: intermediate            # beginner | intermediate | senior
kind: lab                      # lab | break-and-fix
exampleApp: false
editorFiles: [Dockerfile, main.go]
hints:
  - Which stage actually needs the Go toolchain?
  - "COPY --from=<stage> copies files between stages."
checkTimeoutSeconds: 180       # optional
setupTimeoutSeconds: 120       # optional
```
There is no sandbox-image field in the MVP: every Lab uses the Sysbox dind sandbox.
