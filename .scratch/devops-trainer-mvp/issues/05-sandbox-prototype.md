# Prototype: per-Lab Docker-in-Docker sandbox behind a browser terminal

Type: prototype
Status: resolved
Blocked by: 02, 03

## Question

Try Sysbox first, falling back to privileged dind (see the isolation research ticket). Does a throwaway per-Lab container with its own Docker engine, driven from xterm.js over a WebSocket, feel good enough to use within the 8 GB budget? Measure: cold start to a usable prompt, RAM with one idle Lab and with one Lab building a multi-stage image, time to reset, and whether `setup.sh` and `check.sh` can run inside it cleanly. The answer decides the sandbox design, or forces a fallback, and is likely worth an ADR.

## Comments

### 2026-12-12: prototype built, privileged baseline measured

Prototype (throwaway): [prototype-sandbox/](../prototype-sandbox/). `measure.sh <sysbox|privileged>` runs the numbers; `MODE=<sysbox|privileged> npm start` serves the xterm.js terminal at http://localhost:3999 with Check and Reset buttons and a live RAM readout. The sample Lab ([lab/](../prototype-sandbox/lab/)) is "shrink a Go image below 30 MB", using the real `setup.sh`/`check.sh` shape: one JSON line per criterion.

Privileged `docker:dind` (`--memory 1g --cpus 1`, `registry:2` mirror), from [results-privileged.txt](../prototype-sandbox/results-privileged.txt):

- First cold start to `docker info`: 33.3 s. Later starts: about 11-13 s (reset 10.9 s; server-side "lab ready including setup" 12.8 s).
- Idle RAM: 134 MiB. Peak during setup plus multi-stage build: 486 MiB with a cold mirror, 354 MiB with a warm one.
- `setup.sh` + `check.sh` with the solution: 158 s with a cold mirror, 109 s with a warm one. Unsolved, the check fails correctly on size (412 MB).
- WebSocket terminal: works (dockerode exec with a TTY, resize through control frames). The busybox shell sends a cursor-position query, which xterm.js answers itself.
- Finding: a warm mirror saves network but not layer unpack or the compile under `--cpus 1`, so the check is slow. Candidates: preload base images (Sysbox), raise the CPU cap during a check, or keep a per-Lab inner cache across resets.

Waiting on: the Learner installs Sysbox (needs sudo), then runs `./measure.sh sysbox` and tries the terminal.

### 2026-12-12: Sysbox measured

The Learner installed Sysbox CE 0.7.2 (`sysbox-runc` now listed in `docker info`). It works on this WSL2 kernel with Docker 29.10 on `overlay2`. From [results-sysbox.txt](../prototype-sandbox/results-sysbox.txt), same limits as the privileged run:

- Cold start to `docker info`: 7.6-8.9 s. Reset: 8.8-11.6 s. Lab ready including setup: 6.4-8.2 s.
- Idle RAM: 18-19 MiB. Peak during the multi-stage build: about 150 MiB, cold or warm mirror. It is much lower than the privileged run; accounting may differ under Sysbox **[unverified]**.
- `setup.sh` + `check.sh` with the solution: 79 s (cold mirror), 73 s (warm). All criteria pass. The privileged run had a concurrent linter-research load, so the speed comparison is rough.
- Terminal over WebSocket works, and so do Check and Reset.
- **Gotcha:** `docker cp` (and so dockerode `putArchive`) into a Sysbox container with a volume at `/var/lib/docker` fails with `mkdirat var/lib/docker: directory not empty`. Files go in as a tar stream over `docker exec -i ... tar -x`. The editor-to-sandbox path must use that.

Waiting on: the Learner's verdict on how the terminal feels.

## Answer

**Sysbox is the sandbox.** The Learner tried it in the browser (2026-12-12): the terminal feels fine, and reset (about 9 s) and check (about 75 s) times are acceptable. Recorded as [ADR 0001: one Sysbox container per Lab attempt](../../../docs/adr/0001-sysbox-sandbox-per-lab.md).

- Per Lab attempt: `docker:dind` on `sysbox-runc`, its own `/var/lib/docker` volume, `--memory 1g --cpus 1`, `labnet` plus the `registry:2` mirror. Privileged dind is the fallback behind a flag.
- Budget: about 8 s to a prompt, 18 MiB idle, about 150 MiB peak while building, so several Labs fit in 8 GB.
- `setup.sh` and `check.sh` run cleanly inside. Printing one JSON line per criterion worked in the prototype; the lifecycle ticket settles the real contract.
- Files reach the sandbox as a tar stream over `docker exec -i`, because `docker cp` fails under Sysbox.
- Terminal: dockerode exec with a TTY, bridged to xterm.js over a WebSocket, with resize sent as control frames.

Prototype (throwaway, primary source): [prototype-sandbox/](../prototype-sandbox/).
