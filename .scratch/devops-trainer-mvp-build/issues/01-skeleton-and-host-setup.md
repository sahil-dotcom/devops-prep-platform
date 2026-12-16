# 01: Skeleton and host setup

**What to build:** The Learner runs `docker compose up` on a prepared WSL host and gets an empty platform page on localhost. The `app` service (Fastify serving the built React shell) and the `hubmirror` Docker Hub pull-through cache both start. SQLite is created on first run. A README takes a clean WSL2 Ubuntu 24.04 to this point. The API test harness for the spec's first seam exists, with one passing test.

Source: [the MVP spec](../../devops-trainer-mvp/spec.md).

**Blocked by:** None (can start immediately)

**Status:** done

- [x] `docker compose up` starts `app` and `hubmirror`; the page loads at a `127.0.0.1` address and is not reachable on other interfaces
- [x] `app` mounts the host Docker socket per ADR 0002; no other service does
- [x] `hubmirror` runs `registry:2` as a Docker Hub pull-through cache with a persistent volume, on the `labnet` bridge
- [x] The SQLite file is created in the bind-mounted data folder on first run and kept across restarts
- [x] The README covers: Sysbox CE 0.7.2 install (sudo, systemd, no running containers), WSL on NAT networking (not mirrored), 8 GB and 4 CPUs for WSL, Docker with systemd, and resetting progress by deleting the SQLite file
- [x] One root package (TypeScript), a web folder and a server folder; no workspaces
- [x] The API test harness runs the Fastify app in-process (HTTP through `inject`) with its own SQLite file per test; one smoke test passes

## Comments

### 2026-12-12: done

- Port is **3300**, not 3000: 3000 was already taken on this host. `APP_PORT` overrides the host port in Compose. Later tickets: the API is at `127.0.0.1:3300`.
- Node 24 runs the server's TypeScript directly (type stripping), and SQLite is the built-in `node:sqlite`, so there's no server build step and no native module. Imports use `.ts` extensions; enums and namespaces are not allowed (`erasableSyntaxOnly`).
- The API test harness is `testApp(t, { webRoot? })` in the server's test helpers: an in-process Fastify app with its own SQLite file, cleaned up after the test. Run with `npm test`.
- The prototype's hand-made `hubmirror` container and `labnet` network were replaced by the Compose ones (same names; the `hubcache` volume and its cached images were kept). Sandboxes reach the mirror as `hubmirror:5000` on `labnet`.
- `data/` is created by Docker as root, so resetting progress needs `sudo` (documented in the README).
- Not done: the README was not tried on a clean WSL install. That is part of the MVP acceptance run.
