---
id: docker-exits-immediately
track: docker
level: beginner
title: "A container is gone a second after `docker run -d`. How do you find out why?"
---
You run `docker run -d myapp`, get a container ID back, and a second later `docker ps` shows nothing. Walk me through how you find out why.

## Key points
- A container lives only as long as its main process (`ENTRYPOINT`/`CMD`); when that process exits, the container stops.
- A command that daemonises and returns, such as `service nginx start`, ends the main process and so stops the container.
- `docker ps -a` still lists the stopped container; `docker logs` shows what its last run printed.
- `docker inspect` gives the state record: `ExitCode`, `Error`, `OOMKilled` and `RestartCount`.
- `docker events --filter container=<name> --since 10m` shows the start, die, oom, kill and restart sequence.
- A restart policy can hide the exit by bringing the container back, so check `RestartCount` before concluding it never ran.

## Model answer
A container is not a small VM that keeps running on its own. It lives exactly as long as its main process, the `ENTRYPOINT` and `CMD` of the image. When that process exits, for any reason, the container goes to the stopped state, and plain `docker ps` stops showing it.

So the first step is `docker ps -a`, which still lists it with its exit status. Then `docker logs <name>` shows what the process printed before it died. Most cases end here: a missing environment variable, a config file that is not there, a stack trace. Next, `docker inspect <name>` gives the state record. `State.ExitCode` and `State.Error` say how it ended, `OOMKilled` says whether the kernel killed it for memory, and `RestartCount` says whether a restart policy has been bringing it back. `docker events --since 10m --filter container=<name>` shows the order of start, die, oom and restart events, which helps when something is flapping.

A classic cause with an exit code of 0 is a command that daemonises. `CMD service nginx start` starts nginx in the background and returns, so the main process exits cleanly and the container stops. The fix is to run the server in the foreground, for example `nginx -g 'daemon off;'`. If logs are empty and the exit code is non-zero, I override the entrypoint and run it by hand: `docker run -it --entrypoint sh myapp`, then start the command and watch it fail.

## Follow-ups
### The exit code is 0 and the restart policy is `always`. What do you see, and what is the real fix?
The container keeps restarting, with growing delays, and `RestartCount` climbs. The restart policy only hides the problem. The fix is to make the main process stay in the foreground instead of daemonising and exiting.

### Logs are empty and the exit code is 137. What happened?
It was killed with `SIGKILL` (128 + 9) before it printed anything, most often by the OOM killer. `OOMKilled: true` in `docker inspect`, or an `oom` event, confirms it.

## Sources
- Asked in: https://kodekloud.com/blog/docker-interview-questions/ ; https://www.adaface.com/pl/blog/docker-interview-questions ; https://linuxhandbook.com/docker-interview-questions/
- https://docs.docker.com/engine/containers/multi-service_container/
- https://github.com/opencontainers/runtime-spec/blob/main/runtime.md
- https://docs.docker.com/reference/cli/docker/container/logs/
- https://github.com/moby/moby/blob/master/api/swagger.yaml
- https://docs.docker.com/reference/cli/docker/system/events/
- https://docs.docker.com/engine/containers/start-containers-automatically/
