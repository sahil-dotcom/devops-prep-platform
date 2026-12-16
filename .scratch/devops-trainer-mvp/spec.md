# Spec: DevOps interview prep platform MVP (Docker Track)

Status: ready-for-agent

Source: the completed Wayfinder map, [map.md](map.md), and its 13 resolved tickets. Vocabulary follows [GLOSSARY.md](../../GLOSSARY.md). Respect [ADR 0001: one Sysbox container per Lab attempt](../../docs/adr/0001-sysbox-sandbox-per-lab.md) and [ADR 0002: the backend container holds the host Docker socket](../../docs/adr/0002-backend-holds-docker-socket.md).

## Problem Statement

The Learner wants to go from beginner to senior DevOps interview readiness, but reading about Docker does not prepare them for interviews that probe hands-on experience and trade-offs. They need real practice: writing Dockerfiles, running containers, debugging broken setups, and explaining their choices out loud. All of it has to run on their own laptop (WSL2, Ubuntu 24.04, 8 GB and 4 CPUs for WSL), with no paid cloud and no risk to the host.

## Solution

A locally hosted, single-Learner web app started with one `docker compose up`. The MVP delivers the Docker Track end to end:

- **Labs** at three Levels (Beginner, Intermediate, Senior), including Break-and-fix Labs. The Learner works in an in-browser editor and a real terminal attached to a throwaway sandbox with its own Docker engine. A check decides pass or fail per criterion.
- **Interview Questions** answered in writing. The Learner ticks the Key points they covered, then sees the Model answer and Follow-ups.
- **A learning path** with Next up, Level completion and a Review list of weak spots.
- **Self-test for content**, so Claude-drafted Labs that do not work are never shown to the Learner.

Everything works offline once the image mirror is warm.

## User Stories

### Setup and running

1. As the Learner, I want to start the whole platform with one `docker compose up`, so that I do not manage several processes.
2. As the Learner, I want a README that takes me from a clean WSL2 Ubuntu 24.04 to a running app (Sysbox install, WSL on NAT networking, 8 GB and 4 CPUs, Docker with systemd), so that setup needs nothing else.
3. As the Learner, I want the app reachable only on localhost, so that nobody on my network can reach a service that holds the Docker socket.
4. As the Learner, I want my progress kept in a local SQLite file that survives restarts, so that I can stop and resume any day.
5. As the Learner, I want to reset all progress by deleting one file, as the README documents, so that I can start over without a special tool.
6. As the Learner, I want leftover sandboxes from a crash removed when the app starts, so that they do not use up memory.
7. As the Learner, I want Labs to work with no internet once the image mirror has been warmed, so that I can practise offline.
8. As the Learner, I want the app to tell me which Labs or Interview Questions it hid at startup and why (in the startup log), so that a missing item is not a mystery.

### Learning path

9. As the Learner, I want to see the Docker Track with its three Levels in order, so that I know the route from Beginner to Senior.
10. As the Learner, I want every Lab and Interview Question open with nothing locked, so that I can jump to what I need.
11. As the Learner, I want one Next up item, the first Lab not yet passed in Level order, so that I always know what to do next.
12. As the Learner, I want each Lab marked passed or not passed, with its number of Attempts and best time, so that I see how I am doing.
13. As the Learner, I want a Level marked complete when every Lab in it has been passed at least once, so that I have a clear milestone.
14. As the Learner, I want each Level to show "answered X of Y Interview Questions", so that I see my interview practice separately from Labs.
15. As the Learner, I want a pass to stay a pass even if I later give up a new Attempt, so that practising again never costs me progress.
16. As the Learner, I want a Review list holding Labs given up and not passed since, Labs passed only with hints, and Interview Questions whose latest answer covered under 60% of Key points, so that I can return to weak spots.
17. As the Learner, I want an item to leave the Review list once a later Attempt passes without hints, or a later answer reaches 60%, so that the list reflects where I am now.
18. As the Learner, I want a Level's completion recalculated when a new Lab appears, so that "complete" always means every visible Lab is passed.

### Starting a Lab

19. As the Learner, I want to open a Lab and see its instructions, so that I know the goal before touching anything.
20. As the Learner, I want a Lab to start a fresh sandbox with its own Docker engine, so that my experiments cannot affect my machine or other Labs.
21. As the Learner, I want a clear Starting state with a spinner while the sandbox comes up and setup runs, so that I know to wait.
22. As the Learner, I want a failed setup to show its log and a Retry button, never counted against me, so that a broken setup is not my fault.
23. As the Learner, I want Labs that need the Example App to have it ready in the sandbox, so that I work on a realistic service with a database.
24. As the Learner, I want each Lab's base images pulled from the local mirror during Starting, so that my checks do not include pull time.

### Working in a Lab

25. As the Learner, I want the IDE layout (instructions and hints on the left, the editor above the terminal in the centre, results on the right, actions in the header), so that everything is visible at once.
26. As the Learner, I want editor tabs only for the Lab's editable files, so that I focus on what matters.
27. As the Learner, I want a real shell in the sandbox in my browser, so that I can run `docker build`, `docker run`, `docker logs` and `docker compose` for real.
28. As the Learner, I want the terminal to resize with the panel, so that output is readable.
29. As the Learner, I want my edits saved to the sandbox about a second after I stop typing, so that commands in the terminal always see what is on screen.
30. As the Learner, I want files I change from the terminal to show in the editor, so that the sandbox is the one source of truth.
31. As the Learner, I want Dockerfile problems flagged as I type (hadolint), with line and column, so that I learn good practice before running a build.
32. As the Learner, I want `compose.yaml` checked against the Compose schema as I type, with autocomplete, so that I catch mistakes early.
33. As the Learner, I want linter warnings and check results in one list with the same shape, so that I read feedback in one place.
34. As the Learner, I want to reveal hints one at a time, so that I take only as much help as I need.
35. As the Learner, I want elapsed active time and my reset count shown and recorded, with no time limit, so that I can track improvement without pressure.

### Checking, resetting, giving up

36. As the Learner, I want to press Check and see each criterion pass or fail with a message (and file and line where relevant), so that I know exactly what is left.
37. As the Learner, I want a check that produces no output or times out shown as a check error, apart from a fail and not counted, so that a broken check is not my fault.
38. As the Learner, I want the check's stderr in a collapsible log, so that I can dig into details when I want.
39. As the Learner, I want the Lab marked Passed when every criterion passes, with a link to Next up, so that I can move on.
40. As the Learner, I want Reset to rebuild the sandbox and rerun setup within the same Attempt, so that I can recover from a mess without losing my Attempt history.
41. As the Learner, I want to give up at any time, after confirming in a dialog, so that I do not give up by accident.
42. As the Learner, I want giving up to show my file beside the Solution with the differences marked, and to let me read the check, so that I learn from what I missed.
43. As the Learner, I want the sandbox kept after Passed or Gave up until I leave or start a new Attempt, so that I can keep exploring.
44. As the Learner, I want to start a new Attempt after Passed or Gave up, so that I can practise a Lab again.

### Leaving and returning

45. As the Learner, I want opening another Lab to free the current sandbox while that Attempt stays Active, so that only one sandbox uses memory at a time.
46. As the Learner, I want returning to an Active Attempt to rebuild the sandbox and restore my saved files, so that I can carry on where I left off.
47. As the Learner, I want an Active Attempt to continue on the current version of a Lab after it is edited, so that content fixes reach me without losing my work (Reset is the way out if they clash).

### Interview Questions

48. As the Learner, I want to answer an Interview Question in a plain text box with no time limit, so that I practise explaining in writing.
49. As the Learner, I want my own file from my latest passed Attempt of a linked Lab shown beside the question, so that I explain my real work as in an interview.
50. As the Learner, I want the Lab's Solution shown instead, with a note, when I have not passed the linked Lab yet, so that the question still makes sense.
51. As the Learner, I want, after submitting, to tick the Key points I covered from a checklist, so that I grade myself honestly before seeing the answer.
52. As the Learner, I want the Model answer revealed only after I have ticked my Key points, so that it does not bias my self-grading.
53. As the Learner, I want unscored Follow-ups, each with a revealable short answer, so that I can go deeper on "why".
54. As the Learner, I want my score to be the share of Key points I ticked, so that it is simple and honest.
55. As the Learner, I want to reveal the Model answer without answering, recorded as 0%, so that I can study when I am stuck.
56. As the Learner, I want each Interview Question to show its latest score and answer count, and let me view past answers, so that I see my progress.

### Content and self-test (the Learner, with Claude as author)

57. As the Learner, I want Labs and Interview Questions stored as plain files in the repo, one folder per Lab and one markdown file per Interview Question, so that Claude can draft and edit them like code.
58. As the Learner, I want a self-test command for one Lab or all Labs, so that Claude proves a Lab works before I see it.
59. As the Learner, I want self-test to fail a Lab whose untouched state already passes, whose Solution does not pass, whose check output is malformed, whose criterion ids differ between runs, or whose check fails on a second run, so that every Lab I see is solvable and fairly checked.
60. As the Learner, I want linter warnings on a Lab's Solution reported by self-test without failing it, so that Claude sees style issues in reference files.
61. As the Learner, I want a Lab hidden everywhere (path, Next up, Review list, Level completion) unless its latest self-test passed for its current content, including the Example App when it uses it, so that I never meet a broken or stale Lab.
62. As the Learner, I want my Attempts on a hidden Lab kept and shown again once it verifies, so that I lose no history.
63. As the Learner, I want an Interview Question with missing Key points, an empty Model answer, an invalid Track or Level, or a link to a Lab file that does not exist hidden at startup, so that I never meet a broken question.
64. As the Learner, I want the Docker Track to contain the 9 Labs and 9 Interview Questions agreed in the syllabus, so that it covers the most-asked Docker interview topics from Beginner to Senior.

## Implementation Decisions

### Stack and deployment
- TypeScript throughout. Frontend: React built with Vite, `monaco-editor` pinned to 0.54.x (later versions break `monaco-yaml`), `monaco-yaml` 5.5.1 with a vendored Compose schema, xterm.js. Monaco must be loaded locally (configure the React wrapper's loader with the bundled Monaco, not its CDN default). Backend: Node with Fastify, dockerode, WebSocket support, SQLite.
- One repo, one root package, no workspaces: a web app folder, a server folder (including the self-test CLI), and a per-Track content folder.
- Compose services:
  - **app**: serves the API, the WebSockets and the built frontend, published on `127.0.0.1` only. It mounts the host Docker socket (ADR 0002). hadolint is baked into its image as a binary called directly. Never use `docker run` per validation, which costs 4 to 20 s.
  - **hubmirror**: `registry:2` as a Docker Hub pull-through cache with a persistent volume, on the `labnet` bridge.
- Sandboxes are not Compose services. The backend creates them, labels them, and removes labelled leftovers at startup. Sandbox create options are fixed in code and never read from content.
- SQLite lives in a bind-mounted data folder.

### Sandbox (ADR 0001)
- One `docker:dind` container per Attempt on `sysbox-runc`, with its own named volume for `/var/lib/docker`, 1 GB memory, 1 CPU, on `labnet`, using the mirror as registry mirror and insecure registry. No `--privileged`, no host socket, no writable host bind mounts. Privileged dind stays a fallback behind a flag, labelled in the UI as weaker isolation.
- Files move in and out only as tar streams over `docker exec -i`. `docker cp` and the Engine archive API fail under Sysbox.
- The terminal is a dockerode exec with a TTY, bridged to xterm.js over a WebSocket, with resize sent as control frames.
- Measured on this machine: about 9 s to a prompt; offline pulls from the mirror take 5 s (`alpine:3.20`) to 83 s (`python:3.12`); a Python app build about 44 to 65 s; a Go multi-stage setup plus check about 75 s, second check about 15 s; the Compose stack about 66 s cold.
- Only one sandbox exists at a time.
- Nested containers cannot resolve names on `labnet`, so nothing a Lab builds may depend on a service name on that network. Pulls through the mirror work because the nested Docker engine itself does them.

### Attempt lifecycle
- An Attempt moves Starting → Active → Passed or Gave up. Reset rebuilds the sandbox and reruns setup inside the same Attempt, incrementing its reset count. A new Attempt starts only after Passed or Gave up.
- Building the sandbox, in order: copy in the Lab's starting files; then the Example App into the app subfolder of `/lab` when the Lab opts in; then run setup; then, on return to an Active Attempt, restore the Learner's saved files.
- Setup failure (non-zero exit or timeout, 120 s default) keeps the Attempt in Starting and shows the log and Retry. It never counts against the Learner.
- Give up is available while Active. It reveals `solution.md` and the check script. The sandbox stays for comparison until a new Attempt starts. After Passed it stays until the Learner leaves.
- Opening another Lab destroys the current sandbox and leaves that Attempt Active.
- Hints are revealed one at a time, and each reveal is recorded. Active time is recorded, with no limit.

### Script and check contract
- `setup.sh` and `check.sh` are streamed into `/run/lab/`, run as root with `/lab` as the working directory, and deleted afterwards.
- Check timeout: 180 s by default. `check.sh` prints one JSON line per criterion to stdout in the shared result shape, which linter results also use:

  ```ts
  type Result = { id: string; title: string; pass: boolean; message?: string; file?: string; line?: number }
  ```

  The Lab passes when every criterion passes. No lines, or a timeout, is a **check error**: shown apart from a fail and not counted. stderr is the collapsible log.
- `lab.yaml`, as settled in the lifecycle ticket. Instructions live in `lab.md`; there is no sandbox-image field.

  ```yaml
  id: docker-shrink-image
  title: Shrink the image below 30 MB
  track: docker
  level: intermediate            # beginner | intermediate | senior
  kind: lab                      # lab | break-and-fix
  exampleApp: false
  editorFiles: [Dockerfile, main.go]
  hints: [ "...", "..." ]
  checkTimeoutSeconds: 180       # optional
  setupTimeoutSeconds: 120       # optional
  ```

- The Lab folder holds `lab.yaml`, `lab.md`, a starting-files folder, `setup.sh`, `check.sh`, `solution.md` (prose), a Solution folder laid over `/lab`, an optional `solution.sh` for steps that are not file edits, and `selftest.json`.

### API (all on localhost)
- **Validation**: the editor debounces about 400 ms, then `POST /api/validate` with `{path, content}`. The backend picks the linter by file type (hadolint for Dockerfiles, the Compose schema through ajv for compose files; JSON-pointer errors mapped to lines with `yaml`'s line counter) and returns `Result[]`. It never touches the sandbox.
- **Saving**: autosave writes editor files into the sandbox's `/lab` about 1 s after typing stops. SQLite copies are saved at each Check and on leaving the Lab.
- **Terminal**: one WebSocket per Attempt.
- **Attempt actions** (start or return, Reset, Retry setup, Check, Give up, reveal hint): plain HTTP requests that wait until the work finishes. No separate event channel; the UI shows progress while a request is open.

### Progress model (SQLite: raw facts only)
- An **Attempt** row: Lab, state, start and end times, active time, reset count, hints revealed, saved files.
- An **Interview answer** row: Interview Question, answer text, Key points ticked, score, timestamp, time spent.
- Derived, never stored: passed, Attempt count, best time, passed without hints, Next up, Level completion, the Review list.
- Rules:
  - Passed stays passed.
  - Next up is the first visible Lab not yet passed, in Level order and then the order Labs are listed within a Level.
  - A Level is complete when all its visible Labs are passed. Interview Questions don't count.
  - An Interview Question is low when its latest answer is under 60%.
  - Resetting all progress means deleting the SQLite file.

### Interview Questions
- One markdown file per Interview Question, with frontmatter fields `id`, `track`, `level`, `title`, and optional `fromLab` with an optional `file`. Body sections: the prompt, `## Key points` (a bullet list), `## Model answer`, and `## Follow-ups`, each a `###` heading with a short answer below it.
- Flow:
  1. Write the answer.
  2. Submit, and the Key points appear as a manual checklist (no keyword matching).
  3. The Model answer and Follow-ups are revealed.
- Score is ticked ÷ total. Revealing without answering records 0%.
- With `fromLab` (and `file`), show that file from the Learner's latest passed Attempt of the Lab. If the Lab isn't passed yet, show the Solution's version with a note. `fromLab` without `file` shows no file.

### Self-test and visibility
- A CLI runs self-test for one Lab or all Labs. Each run starts from a fresh sandbox. Steps 1 to 5 decide pass or fail; step 6 only warns:
  1. `lab.yaml` passes the schema, and every editor file exists after setup.
  2. Setup exits 0 within its timeout.
  3. The check on the untouched state: no check error, every line valid, at least one criterion fails.
  4. After applying the Solution (the overlay, then `solution.sh` if present), every criterion passes, with the same set of criterion ids as step 3.
  5. A second check on the solved state still passes.
  6. The linters run on the Solution files.
- It writes `selftest.json` with `{passed, ranAt, contentHash, warnings}`, committed with the Lab. The hash covers every file in the Lab folder, plus the Example App when `exampleApp: true`.
- Startup does not run self-test. It validates every `lab.yaml` against the schema and recomputes hashes. A Lab is **verified** only when its passing result's hash matches. Unverified Labs are hidden everywhere, and the startup log names them with the reason. Their Attempts are kept.
- Interview Questions get a structural check at startup only. Failing questions are hidden the same way. They have no `selftest.json`.
- Passing self-test is the definition of done when Claude drafts or edits a Lab.

### Offline content rules
- Labs use Docker Hub images only: `python:3.12`, `python:3.12-slim`, `golang:1.23-alpine`, `alpine:3.20`, `postgres:16`, plus `scratch`. No `gcr.io` or distroless, because they bypass the mirror. Trivy is not used in any check.
- The Example App vendors its Python wheels. Its Dockerfiles install with `pip install --no-index --find-links wheels`. There is no local package index.
- Each Lab's `setup.sh` pulls the Lab's base images from the mirror, so check time excludes pulls. Labs that pull `python:3.12` raise `setupTimeoutSeconds` (240 for the hardening Lab).

### Example App
Flask served by gunicorn, with Postgres 16, in about 100 lines:
- `GET /health` (no database), `GET /items` and `POST /items` (Postgres).
- Configured only through `DATABASE_URL` and `PORT`.
- A pinned `requirements.txt` (Flask, gunicorn, psycopg) and a vendored `wheels/` folder.
- It ships no Dockerfile: each Lab supplies its own starting Dockerfile, or none.

### Docker Track syllabus

The order listed is the order within each Level.

| Level | Lab (id) | Kind | Check confirms |
|---|---|---|---|
| Beginner | Containerise the Example App (`docker-first-dockerfile`) | lab | builds, runs, `/health` returns 200 on the published port |
| Beginner | Run the app with its database (`docker-app-and-db`) | lab | `docker run` only: items read and written, a named volume, a user-defined network with name resolution |
| Beginner | Fix the crashing container (`docker-fix-crash`) | break-and-fix | missing `DATABASE_URL`, then a bind to `127.0.0.1`; the app is reachable |
| Intermediate | Make rebuilds fast (`docker-layer-caching`) | lab | after an `app.py` edit the dependency layer comes from cache; `.dockerignore` excludes `.git` and `__pycache__` |
| Intermediate | Shrink the image below 30 MB (`docker-shrink-image`) | lab | multi-stage build of a small Go program; final stage `alpine` or `scratch` |
| Intermediate | Fix the Compose startup race (`docker-compose-race`) | break-and-fix | Postgres healthcheck plus `depends_on: condition: service_healthy`; a cold restart leaves the app up with no restarts |
| Senior | Harden the 2 GB image (`docker-harden-image`) | lab | from `python:3.12`: under 200 MB, a non-root user, a token used through a BuildKit secret mount and present in no layer or history entry, the app works |
| Senior | Fix the slow, lossy shutdown (`docker-graceful-shutdown`) | break-and-fix | the shell-form `CMD` is fixed; `docker stop` takes under 3 s and a request in flight completes |
| Senior | Fix the workers that keep getting killed (`docker-oom-restart`) | break-and-fix | `OOMKilled: true` with gunicorn workers SIGKILLed in a loop (the master survives, so no exit 137; see build ticket 18); gunicorn workers sized to the 128 MB limit (or the limit raised with a reason); stays up under a short burst of load |

Interview Questions (3 per Level; 6 linked to a Lab):

| Level | Interview Question | Linked to |
|---|---|---|
| Beginner | Your Dockerfile line by line | `docker-first-dockerfile`, Dockerfile |
| Beginner | A named volume and a user-defined network vs a bind mount and the default bridge | `docker-app-and-db`, no file |
| Beginner | Containers vs virtual machines | standalone |
| Intermediate | Why order matters in a Dockerfile | `docker-layer-caching`, Dockerfile |
| Intermediate | Why multi-stage builds; what distroless or scratch costs | `docker-shrink-image`, Dockerfile |
| Intermediate | When Compose stops being enough (Follow-ups cover the startup race) | standalone |
| Senior | Keeping secrets out of images and proving it | `docker-harden-image`, Dockerfile |
| Senior | PID 1's job and why a shell breaks it (Follow-ups cover OOM and exit 137) | `docker-graceful-shutdown`, Dockerfile |
| Senior | Patching every service after a base-image CVE | standalone |

### Build order (thin vertical slices; each works end to end in the browser before the next starts)
0. Skeleton and host setup: Compose with app and mirror, the README host steps, the server serving an empty frontend, SQLite created on first run.
1. One Lab end to end: load `docker-shrink-image` from content, start an Attempt (sandbox plus terminal), Check shows the results and stores Passed. A bare IDE layout with no editor yet.
2. Editor and validation: Monaco over the editor files, autosave, hadolint and Compose-schema markers, the shared results column.
3. The rest of the lifecycle: Reset, hints, Give up with the Solution side by side, setup failure with Retry, leaving and returning, active time.
4. Self-test: the CLI, `selftest.json`, schema validation at startup, hiding unverified Labs.
5. Learning path: Track page, Levels, Next up, Level completion, the Review list for Labs.
6. Interview Questions: loader and structural check, the answer flow, score, the linked-file panel, the Review list for questions.
7. Content, one Level at a time: the Example App with wheels, then Beginner, Intermediate and Senior Labs and Interview Questions, each Lab passing self-test. Beginner content can begin after slice 4, alongside 5 and 6.

UI rendering decisions from the layout prototype: native `<details>` for logs, `<dialog>` for the Give up confirmation. Header actions by state:
- Active: Reset, Give up, Check.
- Starting: a spinner.
- Setup failed: Retry setup.
- Passed: Reset and Next up.
- Gave up: Start a new Attempt.

### MVP done when
- All 9 Labs are verified and all 9 Interview Questions pass the structural check.
- `docker compose up` works on a clean WSL setup by following the README alone.
- The Learner has passed at least the Beginner Level and answered one Interview Question at each Level on the real app.

## Testing Decisions

- **Good tests** drive external behaviour through the highest seam and assert only on what that seam returns. They never reach into module internals, SQLite rows or dockerode calls.
- **Seam 1: the server's HTTP and WebSocket API, against a real Docker engine with Sysbox** (not a mocked Docker layer). Tests run the Fastify app in-process: HTTP through `inject`, the terminal through a real WebSocket client. They cover whole flows:
  - start an Attempt; autosave; Check with pass, fail and check error; Reset; Give up; leave and return with files restored; setup failure and Retry;
  - validation results for Dockerfiles and compose files;
  - progress: Next up, Level completion, Review list entry and clearing, passed-stays-passed;
  - Interview answers and scores;
  - hiding of unverified Labs and malformed Interview Questions, and their Attempts reappearing.

  Tests use tiny fixture Labs and Interview Questions whose checks build no images (for example asserting a file exists in `/lab`), so each sandbox round takes about 10 s, not 75 s. Every test gets its own SQLite file and cleans up its sandboxes.
- **Seam 2: the self-test CLI.** Running it over the Docker Track is the test that the real content works. The CLI is tested against deliberately broken fixture Labs, each of which it must reject:
  - one whose untouched state passes;
  - one whose Solution fails;
  - one with malformed check output;
  - one with criterion ids that change between runs;
  - one whose check fails on a second run;
  - one with a schema error.

  A good fixture Lab must pass, and editing a verified Lab's file, or the Example App, must make it stale.
- **No automated browser tests in the MVP.** The UI is covered by the MVP-done criterion, the Learner passing the Beginner Level on the real app. Add a Playwright smoke test later only if UI bugs slip through.
- **Prior art**: there is no code yet. The throwaway prototypes are reference only, not test fixtures to copy:
  - the sandbox measurement script and its "shrink the image" Lab, [prototype-sandbox/](prototype-sandbox/);
  - the offline timing scripts, [offline-preload/](offline-preload/).

  The prototype check prints `criterion` instead of `id` and `title`, and does not follow the contract.

## Out of Scope

- Multi-user, authentication, and hosting for anyone else. Exposing the app beyond localhost would also break ADR 0002's assumption.
- Tracks other than Docker. After the MVP they come in this order, each as its own effort: Git, Terraform (on a real AWS account, see Further Notes), CI/CD, Vault.
- LLM-graded Interview feedback, including a local Ollama.
- Paid cloud services of any kind. The Terraform Track, after the MVP, is the one planned exception: it uses a real AWS account and only free-tier services (see Further Notes).
- Timed interview-pressure mode, and spaced repetition.
- Linters beyond hadolint and the Compose schema: actionlint, tflint, terraform, trivy and checkov arrive with their Tracks.
- A local package index, `gcr.io` or distroless images, and preloading images into sandbox volumes (measured slower than pulling from the mirror).
- A reset-progress button, and charts of past Interview answers.

## Further Notes

- Sysbox CE 0.7.2 is not officially supported on WSL2. WSL must stay on NAT networking, because mirrored networking breaks Sysbox. Installing it needs sudo, systemd and no running containers.
- `docker stats` shows the host's total memory for Sysbox sandboxes. The 1 GB limit is enforced inside (cgroup `memory.max`).
- Not yet verified:
  - that the OOM Lab's 128 MB limit works with a real gunicorn process inside the 1 GB sandbox;
  - ~~that `monaco-yaml` with Monaco 0.54.x behaves correctly in a browser~~: verified in Chrome 159 on 2026-12-13 (build ticket 05).
- Terraform Track (after the MVP; ADR 0003, decided 2026-12-14): Labs run against a real AWS account, not LocalStack. Since 2026-03-23 LocalStack's free Hobby plan needs an auth token per Learner and re-activates online every 24 h. The Track needs these changes to this spec:
  - Internet access. This is an exception to "works offline once the mirror is warm" (user story 7).
  - A Track-level sandbox image with `terraform`, AWS CLI v2 and `jq`, which `docker:dind` lacks; `lab.yaml` has no sandbox-image field yet. It also needs the pinned AWS provider preloaded (about 794 MB, cold `init` 87 s), with each Lab's `.terraform.lock.hcl` in its starting files.
  - Short-lived STS credentials from an assumed Lab role, injected as environment variables into every exec. No static access keys in Lab files or the repo.
  - A dedicated sandbox account on the Paid plan, with a budget of about USD 5 whose action denies the Lab role. The Lab role is limited to S3, DynamoDB, SQS, SNS and SSM, in one region, on resources tagged for the Track (permissions boundary, plus an SCP if the account is in an Organization).
  - A new `teardown.sh` in each Lab folder, run when an Attempt is Passed, Given up, Reset or abandoned. A sweep deletes anything still tagged with the Attempt id.
  - Free-tier services only: no Secrets Manager, customer-managed KMS keys, DynamoDB on-demand, EC2, NAT or RDS.
  - Details, Lab ideas and open items: [terraform-research.md](../terraform-track/research/terraform-research.md).
- Decision records: the map [map.md](map.md) and its tickets in [issues/](issues/) hold the reasoning behind every decision above.
