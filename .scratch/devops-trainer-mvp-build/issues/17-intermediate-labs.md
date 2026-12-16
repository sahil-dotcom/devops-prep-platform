# 17: Intermediate Labs

**What to build:** The Learner can do the three Intermediate Labs from the syllabus, each verified by self-test.

Source: [the MVP spec](../../devops-trainer-mvp/spec.md).

**Blocked by:** 15 (Example App)

**Status:** done

- [x] `docker-layer-caching` (lab): after an `app.py` edit the dependency layer comes from cache; `.dockerignore` excludes `.git` and `__pycache__`
- [x] `docker-shrink-image` (lab): finished with hints and instructions; the final stage is `alpine` or `scratch`, never distroless
- [x] `docker-compose-race` (break-and-fix): a Postgres healthcheck plus `depends_on: condition: service_healthy`; a cold restart leaves the app up with no restarts
- [x] Each has instructions, ordered hints, a Solution folder and `solution.md`; Docker Hub images only; every Lab passes self-test and its `selftest.json` is committed

## Comments

**2026-12-13, Claude:** Done. All three Labs pass `npm run selftest -- <id>` with no lint warnings, and each `selftest.json` matches the current content hash.
- `docker-shrink-image` was already built and self-tested before this ticket was claimed. It is unchanged.
- `docker-layer-caching` (lab, `exampleApp: true`, editor files `Dockerfile` and `.dockerignore`). `setup.sh` turns `/lab` into a git repo (with `safe.directory`, because `/lab` belongs to the host uid) and drops a fake `app/__pycache__/*.pyc`. The check has four criteria:
  - `builds` and `health`: `/health` answers on a random host port mapped to 8000. Use `127.0.0.1`, not `localhost`: busybox wget tried IPv6 and failed.
  - `cached`: the check appends a comment to `app/app.py`, runs `docker build --progress=plain`, puts `app.py` back, and passes when the `RUN … pip install` step's `#N` shows `CACHED`.
  - `ignored`: the check builds the context into a throwaway image (`COPY . /ctx`) and runs `find` for `.git` and `__pycache__`. A bare `__pycache__` pattern misses `app/__pycache__`. That is the teaching point, and it is in hint 4.
- `docker-compose-race` (break-and-fix, editor file `compose.yaml`). The Example App does not crash without a database, so the compose `command:` creates the table first (`python -c 'import app; app.db().close()' && exec gunicorn`). With `restart: on-failure`, the broken stack looks up, and only `RestartCount` shows the crash. The check has three criteria: `healthcheck` (defined, and the container is healthy), `depends` (the `com.docker.compose.depends_on` label contains `db:service_healthy:`), and `cold` (no restarts and `/items` answers).
  - The check's cold start is `docker compose down -v`. On a warm volume Postgres starts in well under a second, and the broken stack won the race 5 times out of 5. From an empty volume it lost 4 times out of 4.
  - Postgres trap, measured: on first init, `pg_isready` without `-h` goes healthy about 0.75 s before TCP is up, because the entrypoint's temporary server listens on the socket only. The Solution uses `-h localhost`. A socket-only healthcheck at a 2 s interval passed 4 times out of 4, so the risk is small. If it does fail, the check says so in a message of its own.
- Timing on this machine: self-test took about 4 min for layer-caching and 3.5 min for compose-race. compose-race has `checkTimeoutSeconds: 240` because the check waits for a fresh initdb.
