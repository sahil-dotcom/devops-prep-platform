---
id: docker-ci-build-cache
track: docker
level: intermediate
title: "Ephemeral CI runners start every Docker build cold. How do you make builds fast?"
---
CI runs on ephemeral runners, so every Docker build starts with an empty cache and takes 12 minutes. How do you make it fast and predictable?

## Key points
- On an ephemeral runner the local build cache dies with the runner, so the cache has to be exported somewhere that survives.
- BuildKit can export and import cache with backends such as `inline`, `registry`, `local`, `gha` and `s3`.
- The default `docker` driver supports only some backends; others need the `docker-container` driver or the containerd image store.
- `mode=min`, the default, caches only layers in the final image; `mode=max` also caches intermediate stages.
- The pattern: `--cache-from type=registry,ref=<repo>:buildcache --cache-to type=registry,ref=<repo>:buildcache,mode=max`.
- `RUN --mount=type=cache` speeds up package installs on one builder, but cache mounts are not exported with the layer cache by default.

## Model answer
The build is slow because every runner starts empty. BuildKit's cache lives on the builder, and on an ephemeral runner the builder is thrown away with the job. Layer ordering in the Dockerfile still matters, but with no cache to reuse it cannot help. So the fix is to store the cache outside the runner and load it at the start of each build.

BuildKit supports cache export and import with several backends: `registry` stores cache as a separate artifact in a registry, `gha` uses the GitHub Actions cache, `s3` and `azblob` use object storage, `local` a directory, and `inline` embeds cache metadata in the image itself. I would usually use the registry backend:

`docker buildx build --cache-from type=registry,ref=myrepo/app:buildcache --cache-to type=registry,ref=myrepo/app:buildcache,mode=max --push -t myrepo/app:$SHA .`

`mode=max` matters for multi-stage builds. The default, `mode=min`, only exports layers that end up in the final image, so the expensive build stage, with compilers and dependency downloads, would not be cached. `mode=max` exports every stage. `inline` cache only supports min mode, which is why it is a poor choice for multi-stage builds. Some backends do not work with the default `docker` build driver, so CI typically creates a builder with the `docker-container` driver; `docker/setup-buildx-action` does this.

Two more points. Cache mounts, `RUN --mount=type=cache,target=/root/.cache/pip`, keep package manager caches between builds on the same builder, but they are not part of the exported cache, so on ephemeral runners they help less unless you persist them separately. And the legacy builder is deprecated for Linux images, so everything should go through Buildx and BuildKit. If builds are still slow, a long-lived remote BuildKit builder shared by the runners keeps its local cache warm.

## Follow-ups
### Two branches write to the same cache ref. What goes wrong, and how do you key the cache?
Each build overwrites the other's cache, so both keep missing. Key the cache per branch, for example `buildcache-<branch>`, and read from both the branch's ref and main's ref with two `--cache-from` entries.

### Why might a build still miss the cache even with the cache imported?
Something earlier in the Dockerfile changed: a different base image digest, a build argument, or files in the build context that a `COPY` includes. Check `.dockerignore`, pin the base image, and use `--progress=plain` to see where the first miss is.

## Sources
- Asked in: https://adhdecode.com/interviews/docker/buildkit-and-buildx-internals/ ; https://www.adaface.com/pl/blog/docker-interview-questions
- https://docs.docker.com/build/cache/backends/
- https://docs.docker.com/build/ci/github-actions/cache/
- https://docs.docker.com/build/cache/optimize/
- https://docs.docker.com/engine/deprecated/
