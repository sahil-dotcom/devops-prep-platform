# Preload the Docker Track's images and measure offline Lab times

Type: task
Status: resolved
Blocked by: 07

## Question

Pre-pull the images the Docker Track needs (`python:3.12`, `python:3.12-slim`, `golang:1.23-alpine`, `alpine`, a distroless static image, `postgres:16`; see the [Docker Track MVP syllabus](07-docker-track-syllabus.md)) into the `registry:2` mirror. Decide how the Example App's pip packages are served without internet: a local package index, or wheels baked into the sandbox. Then cut the network and measure setup and check times for representative Labs (a Python build, the Go multi-stage build, the Compose stack). Record the commands, the mirror's disk size and the timings, so the roadmap can plan around them. Trivy is out: no check depends on it.

## Answer

Done on 2026-12-12; the decisions were confirmed by the Learner. Scripts and raw output: [offline-preload/](../offline-preload/) (`lib.sh`, `offline.sh`, [results-offline.txt](../offline-preload/results-offline.txt)). The Flask app there is a throwaway stand-in, not the Example App.

**What was done**
- Restarted the `hubmirror` pull-through cache (`registry:2` on `labnet`, volume `hubcache`) and warmed it from a Sysbox sandbox with `python:3.12`, `python:3.12-slim`, `golang:1.23-alpine`, `alpine:3.20` and `postgres:16`. Cache size: 674 MB. First pulls took 282 / 44 / 27 / 9 / 97 s.
- Downloaded the stand-in app's wheels with `pip download` in `python:3.12-slim`: 12 wheels, 5.3 MB.
- Measured offline: the sandbox and mirror sat on an `--internal` network with the mirror disconnected from the internet, and `pypi.org` was confirmed unreachable.

**Offline timings** (new Sysbox sandbox, 1 GiB, 1 CPU)
- Sandbox to a prompt: 9 s.
- Pulls from the mirror: `python:3.12` 83 s, `postgres:16` 43 s, `golang:1.23-alpine` 25 s, `python:3.12-slim` 16 s, `alpine:3.20` 5 s.
- Python app build with vendored wheels: 65 s including the slim pull, 44 s with the base already pulled; 14 s to rebuild after an `app.py` edit.
- Compose stack (app + `postgres:16`) from cold, up and healthy: 66 s; endpoints work; 158 MiB used.
- Go multi-stage Lab: setup + check 75 s, second check 15 s.

**Facts found**
- Containers nested inside the sandbox cannot resolve names on the sandbox's network. A local pip index works only with `--add-host` or `--network host` on the build command.
- `gcr.io` images (distroless) bypass the Docker Hub mirror and fail offline.
- Sysbox accepts a pre-filled `/var/lib/docker` volume, but copying a 1.5 GB template takes 132 s, slower than pulling from the mirror.
- The 1 GiB limit applies inside the sandbox (`memory.max`); `docker stats` shows the host total under Sysbox.
- `pypiserver` needs a writable package folder.

**Decisions**
- **pip offline**: the Example App vendors its wheels in `example-app/wheels/`, and its Dockerfiles install with `pip install --no-index --find-links wheels`. There is no local index. In the hardening Lab, the token guards a build step that reads it from a BuildKit secret mount, not a real private index.
- **Images**: Labs use Docker Hub images only. Distroless is a topic for the multi-stage Interview Question only; the shrink Lab uses `alpine` or `scratch`.
- **No preloading into sandboxes**: each Lab's `setup.sh` pulls its base images from the mirror during Starting, so check times exclude pulls. The hardening Lab sets `setupTimeoutSeconds: 240`. A Reset there costs about 1.5 minutes, which is accepted for the MVP.
- **Trivy**: out, as before.
