# Grilling: MVP architecture and build roadmap

Type: grilling
Status: resolved
Blocked by: 04, 06, 07, 08, 09, 11, 12, 13

## Question

With the sandbox, check contract, syllabus, progress model and rubric format decided, what is the high-level architecture (services in the Compose file, request flows for editor validation, the terminal and Lab checks) and the ordered, module-by-module MVP build roadmap of thin vertical slices to hand to `/to-spec`? Include a coarse order for the post-MVP Tracks (Git, Terraform, Vault, CI/CD).

## Answer

Settled with the Learner on 2026-12-12. The backend's Docker socket is recorded in [ADR 0002: the backend container holds the host Docker socket](../../../docs/adr/0002-backend-holds-docker-socket.md). No new glossary terms.

**Compose services**
- `app`: one Node container. Fastify serves the API, the WebSockets and the built React bundle, published on `127.0.0.1` only. It mounts `/var/run/docker.sock` and uses dockerode to create Sysbox sandboxes on `labnet` (ADR 0002). Sandbox create options are fixed in code, never read from `lab.yaml`.
- `hubmirror`: `registry:2` pull-through cache with the `hubcache` volume, on `labnet`.
- Sandboxes are not Compose services. The backend labels the ones it creates and removes labelled leftovers at startup.
- SQLite in a bind-mounted `./data/`.

**Linters in the MVP**: hadolint baked into the `app` image, and the Compose JSON schema through ajv, which `monaco-yaml` also uses for autocomplete. Every other tool arrives with its Track.

**Request flows**
- Validation: the editor debounces about 400 ms, then `POST /api/validate {path, content}`; the backend picks the linter by file type and returns the shared result shape, shown as Monaco markers and in the results column. It never touches the sandbox.
- Saving: autosave to the sandbox's `/lab` about 1 s after typing stops, by tar over `docker exec`. SQLite copies are kept at each Check and on leaving.
- Terminal: one WebSocket per Attempt, a dockerode exec with a TTY.
- Attempt actions (start, Reset, Check, Give up): plain HTTP requests that wait until the work is done (a Check takes up to 180 s). No separate event channel.

**Repo layout**: one root `package.json` (TypeScript, no workspaces). `web/` is the Vite React app, built into a folder the server serves. `server/` holds Fastify and the `lab:test` CLI. `tracks/docker/` holds `example-app/`, `labs/<id>/` and `interview/<id>.md`. The root also has `compose.yaml`, the `app` Dockerfile, and a `README.md` with the host setup: installing Sysbox, WSL on NAT networking, 8 GB and 4 CPUs, and resetting progress.

**Build roadmap** (thin vertical slices, in order; each works end to end in the browser before the next starts)
0. Skeleton and host setup: `compose.yaml` with `app` and `hubmirror`, the README steps for Sysbox and WSL, Fastify serving an empty React shell, SQLite created on first run.
1. One Lab end to end: load `docker-shrink-image` from `tracks/`, start an Attempt (sandbox plus terminal in the browser), Check shows the results and stores Passed. A bare IDE layout with no editor yet.
2. Editor and validation: Monaco over `editorFiles`, autosave, hadolint and Compose-schema markers, the shared results column.
3. The rest of the lifecycle: Reset, hints, Give up with the Solution side by side, setup failure with Retry, leaving and returning (rebuild plus restoring saved files), active time.
4. Self-test: the `lab:test` CLI, `selftest.json` with the content hash, schema checks at startup, hiding unverified Labs.
5. Learning path: the Track page with Levels, Next up, Level completion, the Review list for Labs.
6. Interview Questions: loader and structural check, answer, tick Key points, Model answer, Follow-ups, score, the `fromLab` file panel, the Review list for questions.
7. Content, one Level at a time: the Example App with `wheels/`, then Beginner, Intermediate and Senior Labs and Interview Questions, each Lab passing `lab:test`. Beginner can begin once slice 4 is done, alongside 5 and 6.

**MVP done** when:
- all 9 Labs are verified and all 9 Interview Questions pass their structural check;
- `docker compose up` works on a clean WSL setup by following the README alone;
- the Learner has passed at least the Beginner Level and answered one Interview Question at each Level on the real app.

**Tracks after the MVP** (each its own Wayfinder effort): Git (the existing sandbox already runs `git`), Terraform on a real AWS account (most interview weight; LocalStack was dropped on 2026-12-14 because its free plan needs an auth token per Learner; the Track needs internet, a Track sandbox image, short-lived credentials and per-Lab teardown, see the Further Notes in [spec.md](../spec.md)), CI/CD (builds on Git and Docker; how pipelines run locally is open), Vault (plugs into Terraform and CI/CD).
