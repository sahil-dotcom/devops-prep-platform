---
id: docker-runtime-architecture
track: docker
level: senior
title: "`dockerd` crashed but containers still run under `containerd-shim-runc-v2`. Explain the process tree."
---
`dockerd` crashed on a host with live-restore enabled. `ps` shows the containers still running, with `containerd-shim-runc-v2` as their parent, and no `runc` processes anywhere. Explain the process tree and what each part does.

## Key points
- `dockerd` handles the API, images, networks and volumes, and hands container lifecycle to `containerd`.
- `containerd` does not run containers itself: it prepares the image and rootfs, then starts a runtime shim for the container.
- `io.containerd.runc.v2` is the binary `containerd-shim-runc-v2`; containerd talks to it over ttRPC, and one shim can serve several containers.
- The shim calls `runc` to create and start the container from an OCI bundle (rootfs plus `config.json`), and `runc` exits once the container is running.
- The shim stays as the container's parent: it holds its stdio, reaps it, and reports its exit status.
- Because the shim, not `dockerd` or `containerd`, is the parent, containers survive those daemons restarting.

## Model answer
There are four layers, and only one of them stays attached to the container.

`dockerd` is the Docker API: it handles the CLI's requests, builds, images, networks and volumes. To actually run a container, it asks `containerd`. containerd is the container supervisor: it pulls and stores images, uses a snapshotter to prepare the container's root filesystem, and then starts a runtime shim for the container. For the default runtime, `io.containerd.runc.v2`, that is the binary `containerd-shim-runc-v2`. containerd and the shim talk over ttRPC, and one shim process can serve several containers, such as the containers of one pod in Kubernetes.

The shim does the low-level part through `runc`. `runc` is the reference OCI runtime: a command-line tool that takes an OCI bundle, a root filesystem and a `config.json`, creates the namespaces and cgroups, applies seccomp and capabilities, and starts the process, following the OCI create, start, kill and delete lifecycle. Then `runc` exits. It does not stay around, which is why there are no `runc` processes in `ps`, and why a dozen containers do not mean a dozen `runc` processes.

The shim stays. It is the container process's parent: it holds the container's stdin, stdout and stderr, acts as a subreaper so it collects the exit status, and reports events back to containerd. Because the parent is the shim, and not `dockerd` or `containerd`, those daemons can crash or restart without the kernel killing the containers. When `dockerd` comes back with live-restore on, it reconnects through containerd to the existing shims.

So the tree is `systemd` → `containerd-shim-runc-v2` → the container's PID 1, with `dockerd` and `containerd` as separate daemons on the side.

## Follow-ups
### What changes when the kubelet talks to containerd over CRI instead of going through `dockerd`?
The kubelet uses containerd's CRI plugin directly, so `dockerd` is not involved at all: no Docker networks, volumes or `docker ps` view of Pods. The shim and `runc` layers are the same, and `crictl` replaces the Docker CLI for debugging.

### Why would you swap `runc` for another runtime, and where does that plug in?
For stronger isolation, such as gVisor (`runsc`) or Kata Containers, which run containers behind a user-space kernel or a lightweight VM. They plug in as a different shim and runtime in containerd's configuration, chosen per container, or with a RuntimeClass in Kubernetes.

## Sources
- Asked in: https://github.com/bregman-arie/devops-exercises/blob/master/topics/containers/README.md ; https://adhdecode.com/interviews/docker/container-runtime-architecture/ ; https://kodekloud.com/blog/docker-interview-questions/
- https://github.com/containerd/containerd/blob/main/docs/runtime-v2.md
- https://github.com/opencontainers/runc
- https://github.com/opencontainers/runtime-spec/blob/main/runtime.md
- https://docs.docker.com/engine/daemon/live-restore/
- Unverified: that containers survive daemon restarts because the shim is their parent is only partly supported by the containerd docs.
