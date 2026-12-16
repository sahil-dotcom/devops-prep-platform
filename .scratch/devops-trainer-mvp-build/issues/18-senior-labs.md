# 18: Senior Labs

**What to build:** The Learner can do the three Senior Labs from the syllabus, each verified by self-test.

Source: [the MVP spec](../../devops-trainer-mvp/spec.md).

**Blocked by:** 15 (Example App)

**Status:** done

- [x] `docker-harden-image` (lab): from `python:3.12`: under 200 MB, a non-root user, a token used only through a BuildKit secret mount (not a real private index) and present in no layer or history entry, the app works; `setupTimeoutSeconds: 240`
- [x] `docker-graceful-shutdown` (break-and-fix): the shell-form `CMD` is fixed by exec form or `--init`; `docker stop` takes under 3 s and a request in flight completes
- [x] `docker-oom-restart` (break-and-fix): exit 137 with `OOMKilled: true`; gunicorn workers sized to a 128 MB limit (or the limit raised with a reason); stays up under a short burst of load. First confirm that a real gunicorn process actually triggers the OOM kill at 128 MB inside the 1 GB sandbox, and adjust the limit if not
- [x] Each has instructions, ordered hints, a Solution folder and `solution.md`; Docker Hub images only; no Trivy; every Lab passes self-test and its `selftest.json` is committed

## Comments

**2026-12-13, Claude:** All three Labs are built and pass `npm run selftest -- <id>`. Their `selftest.json` files match the current content hashes.
- `docker-harden-image` (lab, editor file `Dockerfile`). `setup.sh` writes a fresh random token to `/lab/index-token.txt`. `install-private.sh` stands in for the private index: it needs `$INDEX_TOKEN` and installs the module `private_pkg`. The starting Dockerfile leaks the token twice: `ARG` puts it in the history, and `COPY . .` copies the file into a layer. The check builds twice: first with `--secret id=index_token` plus `--build-arg INDEX_TOKEN`, then with the secret only. It has six criteria:
  - `builds`
  - `small`: under 200 MB, counted as the sum of the uncompressed layers from `docker save`. This sandbox uses the containerd image store, where `docker images` / `.Size` shows disk usage, the compressed and unpacked copies together (231 MB for slim plus deps). The classic size is about 158 MB for the Solution and 1181 MB for the starting image. `lab.md` explains this.
  - `non-root`: the uid from `python -c os.getuid()`.
  - `works`: `/health` answers, and `private_pkg` imports.
  - `clean`: the token is in no history entry and in no blob of `docker save`. Blobs are gunzipped first, and the rest are scanned raw.
  - `secret`: the build without the `--build-arg` succeeds.
  - The Solution uses `--mount=type=secret,id=index_token,env=INDEX_TOKEN` and a numeric `USER 10001` (hadolint DL3066).
- `docker-graceful-shutdown` (break-and-fix, editor file `Dockerfile`). `work.py` adds `GET /work`, which takes 2 s. The broken `CMD gunicorn work:app` keeps dash as PID 1, because dash does not exec a single `-c` command. Measured: broken 10.2 s and exit 137, fixed 1.4 s and exit 0.
  - The stop is timed from the `kill` event in `docker events` to `State.FinishedAt`. Wall-clock time and the `die` event both include 1.5 to 2 s of Docker teardown in the nested sandbox, so the correct fix measured 3.2 to 3.4 s by wall clock.
  - **`--init` is not a fix.** Measured: tini forwards SIGTERM to `sh`, `sh` dies, and gunicorn goes with it. The stop is fast (exit 143), but the request in flight is lost. The ticket's "or `--init`" is wrong. `solution.md` explains why, and `STOPSIGNAL SIGKILL` fails the in-flight criterion too.
- `docker-oom-restart` (break-and-fix, editor file `compose.yaml`), **changed from the spec (the user's decision, 2026-12-13)**. Measured at 128 MB in the sandbox: the kernel OOM-kills a gunicorn worker, never the master (PID 1), and the master respawns it. The container stays Up, `RestartCount` stays 0, `OOMKilled` is true, and the logs show `Worker … was sent SIGKILL! Perhaps out of memory?`. Exit 137 never happens. `--preload` does not change that: the copy-on-write pages are charged once, so nothing is killed. The user chose to teach the worker loop, and the title became "Fix the workers that keep getting killed". The id stays the same. The syllabus row in `spec.md` and `07-docker-track-syllabus.md` is updated.
  - `wsgi.py` gives each worker a 16 MB cache. Measured: 1 worker uses 55 MB and 2 use 95 MB. 3 or more are killed in a loop. The starting file has `WEB_CONCURRENCY: "5"`, and `memswap_limit` equals `mem_limit`, so swap cannot hide the kills.
  - The check runs `up -d --force-recreate` and sends 40 parallel `/health` requests. It has three criteria: `limit` (≤128 MB, or higher with a `#` comment within 2 lines above `mem_limit`), `no-oom` (no SIGKILL lines and `OOMKilled` false), and `burst` (all 40 answered).
- Self-test took about 2 min for graceful-shutdown, about 3 min for oom-restart, and about 10 min for harden-image (the `python:3.12` pull plus two `docker save` scans). harden-image has `checkTimeoutSeconds: 300`.
