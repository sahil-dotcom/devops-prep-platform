---
id: docker-multi-arch
track: docker
level: intermediate
title: "Pods on new Graviton nodes fail with `exec format error`. What happened, and how do you build for both?"
---
You add AWS Graviton (arm64) nodes to the cluster, and pods scheduled there fail at once with `exec format error`. The same images work on the x86 nodes. What happened, and how do you build images that run on both?

## Key points
- `exec format error` is the kernel's `ENOEXEC`: the binary is for a different CPU architecture.
- An image index lists one manifest per platform, with `os` and `architecture`, and the runtime pulls the one matching the node.
- `docker buildx imagetools inspect <image>` shows which platforms a tag really contains.
- Build both with `docker buildx build --platform linux/amd64,linux/arm64 --push`.
- Three strategies: QEMU emulation (simple but much slower), native builder nodes per architecture, or cross-compiling with `FROM --platform=$BUILDPLATFORM` and `TARGETARCH`.
- Multi-platform output needs the containerd image store or the `docker-container` driver.

## Model answer
The images were built on x86 CI runners for `linux/amd64` only. When an arm64 node pulls the tag, there is no arm64 variant, so it gets the amd64 image, and when the kernel tries to run an x86 binary on an ARM CPU, `execve` fails with `ENOEXEC`, which the runtime reports as `exec format error`. `docker buildx imagetools inspect myrepo/app:tag` confirms it: it lists the platforms in the tag, and only `linux/amd64` is there.

The fix is multi-platform images. A multi-platform tag points to an image index, a list of manifests, one per platform. Each node's runtime picks the entry matching its own OS and architecture. So one tag works everywhere as long as every variant is built. With Buildx that is `docker buildx build --platform linux/amd64,linux/arm64 -t myrepo/app:$SHA --push .`. The output has to go to a registry, or to the containerd image store, because the classic local image store cannot hold multi-platform images.

How the arm64 variant gets built is the real choice. QEMU emulation is the simplest, no Dockerfile changes, but it is much slower, often several times, for compile-heavy builds. Native builders, an arm64 runner or a Buildx builder with an arm64 node added, build at full speed. Cross-compiling is fastest when the language supports it, such as Go or Rust: the build stage runs on the runner's native platform with `FROM --platform=$BUILDPLATFORM golang AS build`, compiles for `$TARGETOS/$TARGETARCH`, and only the small final stage is per-platform.

Until every image has an arm64 variant, I would stop the failures by keeping those workloads off arm64 nodes with a `nodeSelector` on `kubernetes.io/arch: amd64` or taints, and add a CI check that every image tag contains both platforms.

## Follow-ups
### The arm64 build under QEMU takes 40 minutes. What do you change?
Stop emulating the compile step. Cross-compile in a build stage that runs on `$BUILDPLATFORM`, or add a native arm64 builder node, so only a cheap final stage, or nothing, runs under emulation.

### Your base image is only published for amd64. What happens?
The arm64 build fails or runs an amd64 base under emulation. Choose a base image that is itself multi-platform, and check with `imagetools inspect`.

## Sources
- Asked in: https://adhdecode.com/interviews/docker/buildkit-and-buildx-internals/ ; https://www.secondtalent.com/interview-guide/docker/
- https://man7.org/linux/man-pages/man2/execve.2.html
- https://github.com/opencontainers/image-spec/blob/main/image-index.md
- https://docs.docker.com/reference/cli/docker/buildx/imagetools/inspect/
- https://docs.docker.com/build/building/multi-platform/
