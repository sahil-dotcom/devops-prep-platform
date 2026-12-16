# 16: Beginner Labs

**What to build:** The Learner can do the three Beginner Labs from the syllabus, each verified by self-test.

Source: [the MVP spec](../../devops-trainer-mvp/spec.md).

**Blocked by:** 15 (Example App)

**Status:** done

- [x] `docker-first-dockerfile` (lab): builds, runs, `/health` returns 200 on the published port
- [x] `docker-app-and-db` (lab): `docker run` only; items read and written; a named volume for data; a user-defined network with name resolution
- [x] `docker-fix-crash` (break-and-fix): missing `DATABASE_URL`, then a bind to `127.0.0.1`; the app ends up reachable
- [x] Each has instructions, ordered hints, a Solution folder, and `solution.md`; the order listed is the order within the Level
- [x] Docker Hub images only; `setup.sh` pulls the base images; every Lab passes self-test and its `selftest.json` is committed

## Comments

**2026-12-13, Claude:** Done. All three are under `tracks/docker/labs/` and pass self-test with no linter warnings (`npm run selftest <id>`, about 9 minutes in total). Each `selftest.json` is written. The repo is not under git, so "committed" means the files are in place.
- `docker-first-dockerfile`: the starting `Dockerfile` is only `FROM python:3.12-slim`, so the untouched state builds, but the container exits at once. The check runs the image with `-P` and a placeholder `DATABASE_URL`, then asks `docker port` where it landed. So the Learner needs `EXPOSE` as well as `PORT`, and the "no port is published" message says so.
- `docker-app-and-db`: setup builds the image `example-app` from a Dockerfile inlined in `setup.sh`, so lab 1's answer is not in `/lab`. The check looks at what is running, whatever the names. It finds the containers by `ancestor=example-app` and `ancestor=postgres:16`, then checks four things. First, a POST then GET of `/items` on `localhost:8000`. Second, a volume mount at `/var/lib/postgresql/data` whose name is not 64 hex characters, which would mean an anonymous volume. Third, a shared network other than bridge, host or none, with a `DATABASE_URL` host that is not an IP address. Fourth, no `com.docker.compose.project` label. The editor file is `run.sh`, a scratch file for the commands. `solution.sh` runs the Solution's copy.
- `docker-fix-crash`: setup starts `db` on `appnet` with the volume `pgdata`, then runs `/lab/run.sh`, so the Learner arrives at a crashed `app`. The bugs come in order: `run.sh` passes no `DATABASE_URL`, and the `Dockerfile` has no `PORT`, so gunicorn binds `127.0.0.1`. The check needs the container `app` running, `/health` answering on 8000, and `/items` answering 200. Any fix that behaves that way passes: `ENV` or `-e PORT`, or `--bind 0.0.0.0`.
- For 19 (Interview Questions): `docker-first-dockerfile` links to `Dockerfile` as planned. `docker-app-and-db` has `run.sh`, if a `file` link is wanted after all.
