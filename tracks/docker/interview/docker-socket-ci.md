---
id: docker-socket-ci
track: docker
level: senior
title: "Jenkins agents build images through a mounted `docker.sock`. What is the risk, and what do you build instead?"
---
Your Jenkins agents build images by mounting `/var/run/docker.sock` into the agent container. Security flags it as critical. Explain the risk, and design a safer CI build setup.

## Key points
- The Docker daemon runs as root, and anyone who can talk to its API can start a container with the host's `/` mounted and change it freely.
- Docker states that access to the socket (the `docker` group) is equivalent to root on the host; a socket mount gives every CI job that power.
- Docker-in-Docker is not a clean fix: the dind container needs `--privileged`, even in its rootless variant.
- Rootless BuildKit runs `buildkitd` as non-root; in a container it needs seccomp and AppArmor relaxed, or a weaker process sandbox.
- A remote daemon's API must never be exposed over plain HTTP; use TLS or SSH (`DOCKER_HOST=ssh://...`).
- Run untrusted builds on short-lived, single-tenant runners or VMs, so a compromise does not reach other jobs.

## Model answer
The socket is the Docker daemon's full API, and the daemon runs as root. Anything that can talk to it can run `docker run -v /:/host --privileged ...` and get a root shell on the host, read every other container's secrets, or change the host itself. Docker's own docs say that membership of the `docker` group is root-equivalent. Mounting the socket into a CI agent hands that to every pipeline, including a pull request from someone who only edited a Jenkinsfile. It also breaks isolation between jobs: one job can see, stop or exec into another job's containers.

The obvious alternative, Docker-in-Docker, runs a separate daemon inside the job, but that container needs `--privileged`, even the rootless dind image, so it trades one root path for another.

What I would build, depending on how trusted the code is:

- Builds that do not need a daemon. Rootless BuildKit runs `buildkitd` as an ordinary user, and tools such as Buildah build images without a daemon. In a container, rootless BuildKit still needs seccomp and AppArmor relaxed, or `--oci-worker-no-process-sandbox`, which weakens isolation inside the builder, so it is better than root but not a full sandbox.
- A remote build service. A shared BuildKit cluster, reached over mutual TLS, so jobs send build requests but never get a Docker API. This also gives a warm cache.
- Isolation by machine. For untrusted code such as pull requests from forks, each job gets a fresh, short-lived VM or microVM that is destroyed afterwards, so even a full escape reaches nothing else.

Around that: separate runners for trusted and untrusted pipelines, no long-lived credentials on runners, and if any remote Docker API remains, TLS or SSH only, never plain TCP.

## Follow-ups
### After thousands of builds, the build host's disk is full of dangling images. How do you clean up safely?
Schedule `docker image prune` and `docker buildx prune` with `until` filters, and set BuildKit's garbage collection limits so the cache stays under a fixed size. On ephemeral runners the problem goes away, because the disk is thrown away with the runner.

### Is a read-only socket mount safe?
No. Mounting the socket file read-only does not restrict the API: the client can still send any request through it. Only an authorization plugin or a filtering proxy limits what callers can do.

## Sources
- Asked in: https://adhdecode.com/interviews/docker/docker-in-docker-and-ci-patterns/ ; https://github.com/bregman-arie/devops-exercises/blob/master/topics/containers/README.md
- https://docs.docker.com/engine/security/
- https://docs.docker.com/engine/install/linux-postinstall/
- https://docs.docker.com/engine/security/rootless/tips/
- https://github.com/moby/buildkit/blob/master/docs/rootless.md
- Unverified: short-lived single-tenant runners for untrusted builds is accepted practice, not traced to a primary source.
