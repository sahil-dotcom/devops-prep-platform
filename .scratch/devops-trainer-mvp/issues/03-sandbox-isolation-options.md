# Research: Docker-in-Docker isolation options on WSL2

Type: research
Status: resolved

## Question

For a per-Lab sandbox container that runs its own Docker engine on Docker 29 in WSL2 (Ubuntu 24.04), which isolation approach should the prototype try first: privileged `docker:dind`, rootless dind, or Sysbox? Compare each on host-escape risk, compatibility with WSL2's kernel, cold-start time, memory footprint, and whether nested image pulls can share a cache. Also: how does the per-Lab container reach images without re-pulling base images every Lab (registry mirror, shared volume)?

## Answer

Findings: [research/sandbox-isolation-options.md](../research/sandbox-isolation-options.md).

- **Try first**: Sysbox (`docker:dind` with `--runtime=sysbox-runc`). It is the only option with no `--privileged` and no host socket, and root inside the sandbox maps to an unprivileged host user. It is not officially supported on WSL2, but there are reports of it working with systemd enabled. It breaks under `networkingMode=mirrored`, so keep WSL on its default NAT networking.
- **Fallback**: privileged `docker:dind`, behind a flag. A breakout from it reaches the WSL distro and `/mnt/c`.
- **Rootless dind**: skip it as an isolation measure, because it still needs `--privileged`.
- **Image cache**: use a shared `registry:2` pull-through cache, with each Lab's inner `dockerd` started with `--registry-mirror`. It covers Docker Hub only; load non-Hub images from a read-only `docker save` tarball. Never share one `/var/lib/docker` between Lab containers.
- **Unverified, so the prototype must test**: Sysbox with Docker 29 and its containerd image store; actual cold-start time and RAM use.
