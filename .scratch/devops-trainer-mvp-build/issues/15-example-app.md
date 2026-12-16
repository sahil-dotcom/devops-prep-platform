# 15: Example App

**What to build:** Labs can opt in to the Example App, a small Flask service with Postgres, ready in the sandbox and working offline.

Source: [the MVP spec](../../devops-trainer-mvp/spec.md).

**Blocked by:** 10 (Hide unverified Labs)

**Status:** done

- [x] Flask served by gunicorn, with Postgres 16; `GET /health` (no database), `GET /items`, `POST /items`; configured only through `DATABASE_URL` and `PORT`; about 100 lines
- [x] A pinned `requirements.txt` (Flask, gunicorn, psycopg) plus vendored `wheels/` for `pip install --no-index --find-links wheels`; no Dockerfile is shipped
- [x] `exampleApp: true` copies it into the app subfolder of `/lab` after the starting files and before setup
- [x] A Lab's content hash includes the Example App when it opts in, so editing the app makes those Labs stale
- [x] A fixture Lab using the Example App passes self-test with the network cut (the sandbox on an internal network, as in the preload task)

## Comments

**2026-12-13, Claude:** Done.
- The app is at `tracks/docker/example-app/`: `app.py` (about 50 lines), `requirements.txt` (flask 3.1.2, gunicorn 23.0.0, psycopg[binary] 3.2.10), and `wheels/` (12 wheels, 5.3 MB, for cp312 on x86_64, taken from the offline preload task). There is no Dockerfile.
- Behaviour that Lab authors (16 to 18) can rely on:
  - `DATABASE_URL` is required at import. Without it the process exits with `DATABASE_URL is not set`, so gunicorn's worker fails to boot and the container stops. That is the bug for `docker-fix-crash`.
  - The database is not touched until `/items` is called, so `/health` works with any `DATABASE_URL` value before Postgres is up. `docker-first-dockerfile` can pass a placeholder.
  - The `items` table is created on first use. The app does not crash when Postgres is not ready: `/items` returns 500. So `docker-compose-race` needs its own way to show the race (for example a starting CMD that waits on nothing), or an extension of the app.
  - With `PORT` set, gunicorn binds `0.0.0.0:$PORT` (gunicorn's own default). Without it, it binds `127.0.0.1:8000`.
  - `POST /items` takes `{"name": "..."}` and returns 201 `{id, name}`. A missing name gets 400. `GET /items` returns `[{id, name}]` in id order.
- `exampleAppDir(labDir)` in `content.ts` is `<track>/example-app`. `loadLab` rejects `exampleApp: true` when that folder is missing. `setupLab` copies it to `/lab/app` after `files/` and before `setup.sh`, for both Attempts and self-test.
- `contentHash` reads `exampleApp` from `lab.yaml` and adds the app's files under a `../../example-app/` prefix. Hashes of Labs with `exampleApp: false` are unchanged, so existing `selftest.json` files stay valid.
- `sandboxes()` takes an optional `network`, `labnet` by default. Only the test passes another one.
- Test: `server/selftest.test.ts`, "a Lab using the Example App passes self-test with the network cut…". It creates an internal network, attaches hubmirror to it under the alias `hubmirror`, checks that the sandbox cannot reach pypi.org, then self-tests `st-example-app` against a copy of the real app. That Lab builds from the wheels and checks `/health` plus a write and read of items through `postgres:16` on a user-defined network. It also checks that editing `app.py` changes that Lab's hash but not `fixture-basic`'s. It takes about 8.5 minutes cold.
- The mirror itself stays online in this test, so images not yet in its cache can still be pulled. "Offline" here means the sandbox has no internet: pip has to use the wheels.
