# 02: Start an Attempt with a live terminal

**What to build:** The Learner opens a Lab and gets a working shell inside a fresh sandbox with its own Docker engine. Use a fixture Lab for now. The Attempt shows Starting while the sandbox comes up and setup runs, then Active.

Source: [the MVP spec](../../devops-trainer-mvp/spec.md).

**Blocked by:** 01 (Skeleton and host setup)

**Status:** done

- [x] The content loader reads a Lab folder (`lab.yaml`, `lab.md`, starting files, `setup.sh`) from the Track content folder, and `lab.yaml` is validated against its schema
- [x] Starting an Attempt creates one `docker:dind` container on `sysbox-runc` with its own `/var/lib/docker` volume, 1 GB memory, 1 CPU, on `labnet`, using `hubmirror` as registry mirror. No `--privileged`, no host socket, no writable host bind mounts. The create options are fixed in code, never read from content
- [x] Privileged dind is available only behind a config flag, and the UI labels it as weaker isolation
- [x] Every sandbox is labelled, and labelled leftovers are removed when the app starts
- [x] Starting files are copied into `/lab` as a tar stream over `docker exec -i` (not `docker cp`); `setup.sh` is streamed into `/run/lab/`, run as root in `/lab`, then deleted
- [x] The Attempt is stored with state Starting, then Active once setup exits 0
- [x] A WebSocket per Attempt bridges a dockerode exec with a TTY to xterm.js; resize is sent as control frames
- [ ] A bare Lab page shows the instructions and the terminal (built and bundled, but not yet seen in a browser: the headless browser blocks localhost)
- [x] API tests (real Sysbox engine, fixture Lab with no image builds) cover: start reaches Active, the terminal round-trips a command, startup cleanup removes a labelled leftover

## Comments

### 2026-12-12: done

- **Instance labels**: every sandbox and sandbox volume carries `dip.sandbox=1`, `dip.instance=<instance>` and `dip.attempt=<id>`. Startup and shutdown clean up only their own instance (`INSTANCE`, default `main`; tests use a random one), so running the tests never kills the live app's sandbox.
- **Stdin to the sandbox must be a Buffer**: piping a child process's stdout into a dockerode exec stream delivers 0 bytes. Folders are tarred into memory, then sent in one write. Later tickets that copy files (saving, Solutions, the Example App) must reuse the sandbox module's file helpers, not pipe.
- **Terminal**: early WebSocket frames are queued until the shell starts. BusyBox `sh` sends a cursor-position query (`\x1b[6n`); xterm.js answers it, and test clients must too (see the terminal test helper).
- **Start or resume**: `POST /api/labs/:id/attempts` returns the open Attempt if its sandbox is running, rebuilds it if the Attempt is open but the sandbox is gone, and otherwise starts a new one. Opening a Lab page calls it automatically. "One sandbox at a time" is not done; it belongs to the leave-and-return ticket.
- **Setup failure**: the response carries `setupFailed` and `setupLog` (stdout, stderr and the reason) but they are not stored. A setup timeout is detected by BusyBox `timeout`'s exit code 143.
- **Shutdown**: `server/main.ts` handles SIGTERM and SIGINT (Node as PID 1 ignores them otherwise), so `docker compose down` removes the sandboxes. Measured: stop in 4 s, 0 leftovers.
- **Content**: Labs load from `<contentDir>/<track>/labs/<id>/`. Compose mounts `./tracks` read-only, so edit on the host and restart `app`. An invalid `lab.yaml`, an id or track that doesn't match its folder, or a missing `setup.sh` hides the Lab with a startup log line.
- **Tests need** `docker compose up -d hubmirror` (it creates `labnet`). The suite takes about 45 s.
