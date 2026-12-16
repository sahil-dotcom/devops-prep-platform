---
id: docker-exit-codes
track: docker
level: beginner
title: "What do exit codes 125, 126 and 127 tell you about a failed container?"
---
A deploy fails. One service's container exits with 127, another with 126, and for a third `docker run` itself returns 125 and the container never starts. What does each code tell you, and where do you look next?

## Key points
- 125 means the error is in Docker itself, such as a bad flag or an image that cannot be pulled, not in your app.
- 126 means the command was found but could not be invoked, for example a script without execute permission.
- 127 means the command could not be found: a wrong path, or a binary missing from a slim image.
- Any other code is the exit code of the container's own process, so the app's logs explain it.
- Codes above 128 mean death by signal: 128 + the signal number, so 137 is `SIGKILL` and 143 is `SIGTERM`.
- "exec format error" is the kernel's `ENOEXEC`: the binary is for the wrong architecture or is not a valid executable.

## Model answer
The three codes come from different layers. 125 is returned by `docker run` when the daemon itself fails: an unknown flag, an image that cannot be pulled, a port that is already taken. The container process never ran, so the answer is in the error message from `docker run`, not in container logs.

126 and 127 come from trying to start the container's command, and they follow the shell convention. 127 means the command was not found: the path in `CMD` or `ENTRYPOINT` is wrong, the binary is not in the image, often because a multi-stage build did not copy it into the final stage, or `PATH` is different from what you expected. 126 means it was found but could not be executed: usually an entrypoint script that lost its execute bit, so the fix is `chmod +x` in the build or `COPY --chmod=755`.

Every other code belongs to the application. 1 or 2 is whatever the app chose to exit with, so I read `docker logs`. Codes above 128 mean the process was killed by a signal: 137 is `SIGKILL`, from an OOM kill or a stop timeout, and 143 is `SIGTERM`. I confirm with `docker inspect --format '{{.State.ExitCode}} {{.State.OOMKilled}} {{.State.Error}}'`.

A related trap is `exec format error`. That is the kernel refusing to execute the file: either the binary is for another CPU architecture, or a script has no valid shebang line or has Windows line endings, so the interpreter path is wrong.

## Follow-ups
### The entrypoint is a shell script that works on your laptop but gives `exec format error` on the server. What two causes would you check?
First the architecture: an image built on an arm64 Mac running on an amd64 server, or the reverse. Then the script itself: a missing `#!/bin/sh` first line, or CRLF line endings that make the interpreter path `/bin/sh\r`.

### How do you see the exit code of a container that has already been removed?
You cannot from Docker once it is gone, unless you captured it: `docker events` keeps the `die` event with `exitCode` for a while, and a log driver or orchestrator may have recorded it. This is a reason not to use `--rm` while debugging.

## Sources
- Asked in: https://notes.kodekloud.com/docs/DevOps-Interview-Questions-and-Answers-Scenario-Based-Prep/Docker/Container-Died-with-Exit-Code-137/page.md ; https://kodekloud.com/blog/docker-interview-questions/ ; https://linuxhandbook.com/docker-interview-questions/
- https://docs.docker.com/engine/containers/run/
- https://man7.org/linux/man-pages/man2/execve.2.html
