---
id: docker-pid-1
track: docker
level: senior
title: What is PID 1's job in a container, and what goes wrong when it's a shell?
fromLab: docker-graceful-shutdown
file: Dockerfile
---
In the graceful-shutdown Lab, `docker stop` took ten seconds and dropped the request in flight. Using your fixed Dockerfile, explain PID 1's job in a container and what goes wrong when PID 1 is a shell.

## Key points
- The container's main process runs as PID 1 in its PID namespace, and the container lives as long as it does.
- `docker stop` sends `SIGTERM` to PID 1 only, waits 10 s by default, then sends `SIGKILL`.
- The kernel gives PID 1 no default signal actions: a signal it has no handler for is ignored.
- The shell form `CMD gunicorn ...` runs `/bin/sh -c`, so the shell is PID 1 and does not forward `SIGTERM`.
- The exec form `CMD ["gunicorn", ...]` makes the app PID 1, so it gets `SIGTERM` and drains requests.
- PID 1 must also reap orphaned zombie processes; `--init` (tini) does that for apps that do not.
- Exit code 137 is 128 + 9: the process was killed with `SIGKILL`, by the stop timeout or the OOM killer.

## Model answer
Inside its PID namespace, a container's main process is PID 1, and the container lives exactly as long as that process does. PID 1 has two jobs that other processes do not. It receives the shutdown signal: `docker stop` sends `SIGTERM` to PID 1 and nothing else, waits the grace period (10 s by default), then sends `SIGKILL` to everything. And it adopts every orphaned process, so it has to reap them with `wait()` or they pile up as zombies. PID 1 is also special to the kernel: it gets no default signal actions, so a signal it has not installed a handler for is simply ignored.

The broken Dockerfile used the shell form, `CMD gunicorn work:app`, which Docker runs as `/bin/sh -c "gunicorn work:app"`. In `python:3.12-slim`, `sh` is dash, which does not exec its last command, so PID 1 was the shell and gunicorn was its child. `SIGTERM` went to the shell, which has no handler and does not forward it, so it was ignored. Ten seconds later `SIGKILL` killed everything at once, mid-request, and the container exited 137.

My fix is the exec form, `CMD ["gunicorn", "work:app"]`. gunicorn is now PID 1, it receives `SIGTERM`, stops accepting new connections, lets the request in flight finish, and exits 0 in about a second and a half. If a shell is unavoidable, for example a script that sets things up first, its last line should be `exec gunicorn ...` so gunicorn replaces the shell. `docker run --init` alone does not fix this case: tini becomes PID 1 and forwards `SIGTERM` to the shell, which then dies at once without passing it on. `--init` is the right tool when the app is PID 1 but does not reap zombies or handle signals itself.

## Follow-ups
### A container exits with code 137. What happened?
It was killed with `SIGKILL` (128 + 9). Either `docker stop` ran out of grace period, or the kernel's OOM killer fired; `docker inspect` shows `OOMKilled: true` in the second case.

### In the OOM Lab, workers were OOM-killed but the container never exited. Why?
The OOM killer kills the process using the most memory in the cgroup, which was a gunicorn worker, not the master at PID 1. The master survives and boots a replacement, which is killed again. The only traces are the log lines and dropped requests, and `RestartCount` stays 0.

### How do you fix workers being OOM-killed?
Size the workers to the memory limit, not the CPU count: measure per-worker memory with `docker stats` and set `WEB_CONCURRENCY` to what fits. Or raise the limit and write down why. Keep swap off for the container, or it slows to a crawl instead of failing visibly.

### How does this map to Kubernetes?
Pod termination sends `SIGTERM` to PID 1 of each container, waits `terminationGracePeriodSeconds` (30 s by default), then sends `SIGKILL`. A `preStop` hook can delay `SIGTERM` until the pod is out of the load balancer. OOM kills show as `OOMKilled` with exit code 137.
