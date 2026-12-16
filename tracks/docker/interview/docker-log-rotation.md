---
id: docker-log-rotation
track: docker
level: beginner
title: "A container's 40 GB log file filled the disk. What do you do now, and what do you change?"
---
At 3 a.m. the root disk on a Docker host hits 98%. One chatty container has a 40 GB log file. What do you do right now, and what do you change so it does not happen again?

## Key points
- The default log driver is `json-file`, and by default it does not rotate logs.
- For `json-file`, `max-size` is unlimited by default, and `max-file` only takes effect when `max-size` is set.
- `docker inspect --format '{{.LogPath}}' <name>` finds the file; truncate it, because deleting it does not free space while dockerd holds it open.
- Docker recommends the `local` driver, which rotates by default: 20 MB per file, 5 files, compressed.
- `log-driver` and `log-opts` in `daemon.json` (values as strings) apply only to containers created afterwards, so recreate existing ones.
- With a remote log driver, dual logging keeps a local cache so `docker logs` still works.

## Model answer
Right now, the goal is to free space without losing the service. I find the file with `docker inspect --format '{{.LogPath}}' <name>`, which points into `/var/lib/docker/containers/<id>/<id>-json.log`. If I need the logs I copy the tail somewhere first, then truncate it with `truncate -s 0 <path>`. I do not `rm` it: dockerd still has the file open, so the space is not released until the container restarts, and the disk stays full.

The cause is the default. The `json-file` driver writes everything the container prints to stdout and stderr into one file, and with no `max-size` set it grows forever. So the permanent fix is in `/etc/docker/daemon.json`. Either set `"log-driver": "local"`, which Docker recommends and which rotates by default at 20 MB per file and 5 files, compressed, or keep `json-file` and set `"log-opts": {"max-size": "10m", "max-file": "3"}`. The option values must be strings. After a daemon restart, the new settings apply only to containers created from then on, so existing containers have to be recreated, for example with `docker compose up -d --force-recreate`. A single container can also override it with `--log-opt`.

Longer term, the host should not be the log store. Ship logs to a central system with a logging driver or an agent such as Fluent Bit reading the files. With a remote driver, dual logging keeps a small local cache so `docker logs` keeps working. I would also look at why one service writes 40 GB: debug logging left on is common.

## Follow-ups
### With a remote driver, the app stalls when the log backend is slow. Why, and what does `mode: non-blocking` trade away?
In the default blocking mode, writes to stdout wait until the driver accepts them, so a slow backend slows the app. Non-blocking mode puts logs in a ring buffer (`max-buffer-size`) and drops messages when it is full, trading log completeness for app latency.

### Does log rotation affect `docker logs`?
Yes. `docker logs` can only show what is still in the rotated files on disk, so older lines are gone once they rotate out. That is another reason to ship logs off the host.

## Sources
- Asked in: https://adhdecode.com/interviews/docker/container-logging-drivers/ ; https://www.dataquest.io/blog/docker-interview-questions-and-answers ; https://www.adaface.com/pl/blog/docker-interview-questions
- https://docs.docker.com/engine/logging/configure/
- https://docs.docker.com/engine/logging/drivers/json-file/
- https://docs.docker.com/engine/logging/drivers/local/
- https://docs.docker.com/reference/cli/docker/inspect/
- https://docs.docker.com/engine/logging/dual-logging/
