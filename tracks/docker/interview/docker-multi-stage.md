---
id: docker-multi-stage
track: docker
level: intermediate
title: Why multi-stage? What do you give up with distroless or scratch?
fromLab: docker-shrink-image
file: Dockerfile
---
Here is the multi-stage Dockerfile that got the Go program under 30 MB. Why build it in stages, and what do you give up when the final stage is `scratch` or a distroless image?

## Key points
- The build stage has the compiler, tools and sources; the final stage copies in only the built artifact.
- Nothing from earlier stages reaches the final image except what `COPY --from` brings across.
- A smaller image pulls and starts faster and has fewer packages to carry vulnerabilities.
- `scratch` is empty: no shell, no package manager, no libc, no CA certificates, no timezone data, no users.
- A static binary (`CGO_ENABLED=0` in Go) is needed for `scratch`, since there are no shared libraries.
- Debugging is harder without a shell: use `docker debug`, an ephemeral debug container, or a debug image variant.
- Distroless sits in between: libc, CA certificates and a non-root user, still with no shell or package manager.

## Model answer
The first stage, `FROM golang:1.23-alpine AS build`, has the whole Go toolchain, a few hundred MB, and compiles the program. The final stage starts again `FROM scratch` and does a single `COPY --from=build /app /app`. Only that binary ends up in the image I ship; the compiler, the source and the module cache stay behind in a stage that is never pushed. Before multi-stage builds people chained two Dockerfiles with a script; now it is one file and one build.

The payoff is a few-MB image instead of hundreds: faster pulls, faster cold starts and scale-out, less registry storage, and almost nothing for a scanner to flag, because there is nothing in it but my binary.

What I give up with `scratch` is everything an operating system normally provides. There is no shell, so no `docker exec ... sh` and no shell-form `CMD`. There is no libc, so the binary must be static: `CGO_ENABLED=0` for Go. There are no CA certificates, so outbound TLS fails until I copy `/etc/ssl/certs/ca-certificates.crt` from the build stage. There is no `/etc/passwd`, so I set a numeric `USER`, and there is no timezone data. Distroless images are the middle ground: they add libc, CA certificates, tzdata and a `nonroot` user, still with no shell or package manager. For debugging I attach tools from outside instead: `docker debug`, or an ephemeral debug container in Kubernetes that shares the process's namespaces.

## Follow-ups
### Can you use multi-stage builds for interpreted languages such as Python or Node?
Yes. Build the wheels or `node_modules` in a stage that has compilers and headers, then copy the installed packages or a virtualenv into a slim runtime image. The gain is smaller than for Go, but the build tools stay out.

### What is `--target` for?
It stops the build at a named stage, so one Dockerfile can produce a test or dev image (`--target build`) as well as the production one.

### Your binary in `scratch` fails with "no such file or directory" even though it is there. Why?
It is dynamically linked, and its loader or libc does not exist in `scratch`. Build it statically or use a base that has libc.

### Is a smaller image always better?
Not if it costs the team the ability to operate it. Alpine's musl libc, for example, behaves differently from glibc for some software. Choose the smallest base the app and your debugging practice actually support.
