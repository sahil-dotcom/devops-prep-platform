# Grilling: Docker Track MVP syllabus

Type: grilling
Status: resolved

## Question

Which Labs, Break-and-fix Labs and Interview Questions make up the Docker Track MVP at each Level (Beginner, Intermediate, Senior)? Candidates from the brief: multi-stage builds, layer caching, container networking, volumes, debugging a crashing container, "the 2 GB image failing security scans". What is the smallest set that still proves the platform and covers the most-asked senior interview topics?

## Answer

Settled with the Learner on 2026-12-12. No new glossary terms. No ADR was written, because all of this is cheap to reverse.

**Size**: 9 Labs (3 per Level), with Break-and-fix Labs making up 1, 1 and 2 of them, and 9 Interview Questions (3 per Level). The order listed is the order within each Level, which is the order Next up follows.

**Example App** (`tracks/docker/example-app/`): Python with Flask served by gunicorn, plus Postgres 16. `GET /health` (no database), `GET /items` and `POST /items`. Configured only through `DATABASE_URL` and `PORT`. A pinned `requirements.txt` (Flask, gunicorn, psycopg), about 100 lines. It ships no Dockerfile: each Lab supplies its own starting Dockerfile in `files/`, or none.

**Labs**

| Level | Lab | id | Kind | Check confirms |
|---|---|---|---|---|
| Beginner | Containerise the Example App | `docker-first-dockerfile` | lab | builds, runs, `/health` answers 200 on the published port |
| Beginner | Run the app with its database | `docker-app-and-db` | lab | `docker run` only: items read and written, a named volume for data, a user-defined network with name resolution |
| Beginner | Fix the crashing container | `docker-fix-crash` | break-and-fix | missing `DATABASE_URL`, then a bind to `127.0.0.1`; the app is reachable |
| Intermediate | Make rebuilds fast | `docker-layer-caching` | lab | after an `app.py` edit, the `pip install` layer comes from cache; `.dockerignore` keeps `.git` and `__pycache__` out |
| Intermediate | Shrink the image below 30 MB | `docker-shrink-image` | lab | a multi-stage build of a small Go program in `files/` (from the prototype) |
| Intermediate | Fix the Compose startup race | `docker-compose-race` | break-and-fix | a Postgres healthcheck plus `depends_on: condition: service_healthy`; a cold restart leaves the app up with no restarts |
| Senior | Harden the 2 GB image | `docker-harden-image` | lab | from fat `python:3.12`: under 200 MB, a non-root user, the index token in no layer or history entry (BuildKit secret mount), the app still works. No Trivy |
| Senior | Fix the slow, lossy shutdown | `docker-graceful-shutdown` | break-and-fix | the shell-form `CMD` is fixed (exec form or `--init`); `docker stop` takes under 3 s and a request in flight completes |
| Senior | Fix the workers that keep getting killed | `docker-oom-restart` | break-and-fix | `OOMKilled: true` with gunicorn workers SIGKILLed in a loop (the master survives, so no exit 137; see build ticket 18); gunicorn workers sized to the 128 MB limit (or the limit raised with a reason); the app stays up under a short burst of load |

**Interview Questions** (6 linked with `fromLab`, 3 standalone)

| Level | Interview Question | `fromLab` / `file` |
|---|---|---|
| Beginner | Walk me through your Dockerfile line by line | `docker-first-dockerfile` / `Dockerfile` |
| Beginner | Why a named volume and a user-defined network rather than a bind mount and the default bridge? | `docker-app-and-db` / no file (allowed, since `file` is optional) |
| Beginner | Containers vs virtual machines: what is isolated, what is shared? | standalone |
| Intermediate | Why does order matter in your Dockerfile? | `docker-layer-caching` / `Dockerfile` |
| Intermediate | Why multi-stage? What do you give up with distroless or scratch? | `docker-shrink-image` / `Dockerfile` |
| Intermediate | When does Compose stop being enough, and what pushes you to Kubernetes? | standalone; Follow-ups cover the startup race |
| Senior | How do you keep secrets out of images, and how would you prove an image is clean? | `docker-harden-image` / `Dockerfile` |
| Senior | What is PID 1's job in a container, and what goes wrong when it's a shell? | `docker-graceful-shutdown` / `Dockerfile`; Follow-ups cover OOM and exit 137 |
| Senior | A CVE lands in your base image tomorrow: how do you patch every service? | standalone |

**Images the Track pulls**: `python:3.12`, `python:3.12-slim`, `golang:1.23-alpine`, `alpine`, a distroless static image and `postgres:16`, plus pip packages. Preloading them is now its own task ticket: [Preload the Docker Track's images and measure offline Lab times](13-offline-image-preload.md).

## Comments

- 2026-12-12: taken over by a new session; the earlier claim left no notes.

### 2026-12-12: refined by the image preload task

See [Preload the Docker Track's images and measure offline Lab times](13-offline-image-preload.md). Distroless is dropped from the Labs, because `gcr.io` cannot be mirrored offline: the shrink Lab uses `alpine` or `scratch`. The Example App vendors its wheels in `wheels/`. In the hardening Lab, the token guards a step that reads it from a BuildKit secret mount, not a real private index, and the Lab sets `setupTimeoutSeconds: 240`.
