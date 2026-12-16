---
id: docker-capabilities
track: docker
level: intermediate
title: "A non-root HAProxy must bind port 80, and the team's fix is `--privileged`. What do you do instead?"
---
A non-root HAProxy container must listen on port 80, and the team's fix is to run it with `--privileged`. What do you do instead?

## Key points
- Linux splits root's powers into capabilities that can be granted one at a time; binding ports below 1024 needs `CAP_NET_BIND_SERVICE`.
- `--privileged` grants every capability, access to all host devices, and relaxes AppArmor, SELinux and seccomp, which is far more than one port needs.
- `--cap-drop ALL --cap-add NET_BIND_SERVICE` grants exactly the one capability; the names work with or without the `CAP_` prefix.
- For a non-root process the capability must also reach the binary, for example `setcap cap_net_bind_service=+ep` on it in the image.
- The simplest option is often no capability at all: listen on 8080 inside the container and publish `-p 80:8080`.
- Add `--security-opt no-new-privileges`, and avoid `CAP_SYS_ADMIN`, which the man page calls overloaded.

## Model answer
`--privileged` is the sledgehammer. It gives the container every Linux capability, access to all of the host's devices, and lifts the AppArmor, SELinux and seccomp confinement. A compromise of HAProxy would then be close to root on the host. All we actually need is permission to bind a port below 1024, which is a single capability, `CAP_NET_BIND_SERVICE`.

The simplest fix needs no privilege at all: HAProxy listens on 8080 inside the container and Docker publishes it, `-p 80:8080`. The host port is bound by Docker, not by HAProxy, so the process stays fully unprivileged. If it really must bind 80 inside the container, for example with host networking, I give it just that capability and drop the rest: `--cap-drop ALL --cap-add NET_BIND_SERVICE`. There is a catch for a non-root user: capabilities granted to the container are not automatically effective for a non-root process, so the binary also needs a file capability, `setcap cap_net_bind_service=+ep /usr/local/sbin/haproxy`, set in the Dockerfile. Another route is the `net.ipv4.ip_unprivileged_port_start` sysctl, which is per network namespace and can be lowered for the container with `--sysctl`.

Whatever the route, I harden the rest: `--security-opt no-new-privileges` so nothing can gain privileges through setuid binaries, a read-only root filesystem if the app allows, and no `CAP_SYS_ADMIN`, which covers so much that the man page calls it overloaded. In Kubernetes the same thing is `securityContext.capabilities` with `drop: ["ALL"]` and `add: ["NET_BIND_SERVICE"]`, plus `allowPrivilegeEscalation: false`.

## Follow-ups
### Someone needs `tcpdump` in a production container. Which capabilities would that take, and would you rather use a separate debug container?
Packet capture needs `CAP_NET_RAW`, and often `CAP_NET_ADMIN` for promiscuous mode. I would rather not grant that to the app; a short-lived debug container that joins the app's network namespace with those capabilities, or `nsenter` from the host, keeps it temporary.

### How do you see which capabilities a running container has?
`docker inspect` shows `CapAdd` and `CapDrop` under `HostConfig`, and inside, `grep Cap /proc/1/status` shows the actual sets, which `capsh --decode` turns into names.

## Sources
- Asked in: https://adhdecode.com/interviews/docker/docker-security-capabilities-and-seccomp/ ; https://linuxhandbook.com/docker-interview-questions/ ; https://github.com/bregman-arie/devops-exercises/blob/master/topics/containers/README.md
- https://man7.org/linux/man-pages/man7/capabilities.7.html
- https://docs.docker.com/engine/containers/run/
- https://docs.docker.com/reference/cli/docker/container/run/
- https://kubernetes.io/docs/tasks/configure-pod-container/security-context/
- Unverified: the need for a file capability on the binary for non-root users, and the per-namespace `ip_unprivileged_port_start` route, were not checked against a primary source in the research.
