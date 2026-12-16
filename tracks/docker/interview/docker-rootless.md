---
id: docker-rootless
track: docker
level: senior
title: "A mandate says no container process may run as root on the host. Plan a move to rootless Docker."
---
A security mandate says no container process may run as root on the host. Plan a move to rootless Docker. What changes, and what breaks?

## Key points
- Rootless mode runs both the daemon and the containers inside a user namespace, as an unprivileged user; with `userns-remap` the daemon still runs as root.
- It needs `newuidmap`/`newgidmap` and at least 65,536 subordinate IDs per user in `/etc/subuid` and `/etc/subgid`.
- UID 0 in the container has privileges inside its user namespace only; on the host it maps to an unprivileged ID.
- Ports below 1024 fail unless you lower `net.ipv4.ip_unprivileged_port_start` or give `rootlesskit` `cap_net_bind_service`.
- Resource limits (`--cpus`, `--memory`, `--pids-limit`) only work with cgroup v2 and systemd delegation, and are otherwise ignored.
- Some features are missing: overlay networks and AppArmor are not supported, and `-p` does not keep client source IPs by default.

## Model answer
Rootless mode moves the whole engine out of root. The daemon, containerd and the containers all run as an ordinary user, inside a user namespace. Container root, UID 0, has full privileges inside that namespace, but the kernel maps it to an unprivileged subordinate UID on the host, so an escape lands as a normal user. That is different from `userns-remap`, where containers are remapped but the daemon itself still runs as root.

Planning it, I would work through the prerequisites and the breakage. Each user that runs a daemon needs `newuidmap` and `newgidmap` and a range of at least 65,536 subordinate IDs in `/etc/subuid` and `/etc/subgid`. The daemon runs as a per-user systemd service, with its own socket under `$XDG_RUNTIME_DIR`, so `DOCKER_HOST` changes and every tool that assumed `/var/run/docker.sock` needs updating.

Then what breaks. Ports below 1024 cannot be bound unless I lower `net.ipv4.ip_unprivileged_port_start` or give `rootlesskit` the `cap_net_bind_service` capability. Resource limits only work on cgroup v2 with systemd delegating controllers to the user, and by default only memory and pids are delegated, so CPU and I/O delegation must be turned on, or `--cpus` is silently ignored. Networking goes through a user-mode network stack, which is slower, and published ports do not keep the client's source IP by default, which breaks IP-based logging and allowlists. Overlay networks, AppArmor and checkpointing are not supported, and `overlay2` needs kernel 5.11 or later, otherwise a slower driver is used. File ownership on bind mounts follows the mapped IDs, so volumes created by the old root daemon need their ownership fixed.

So I would pilot it on one class of hosts, test each service against that list, and keep a documented exception path, likely `userns-remap` or a separate VM, for workloads that need what rootless cannot do.

## Follow-ups
### Why might you choose `userns-remap` instead, and what stops working with it?
It keeps the normal root daemon and its full feature set while still mapping container root to an unprivileged host UID. But `--pid=host`, `--network=host` and `--privileged` do not work with it, and host bind mounts need ownership that matches the remapped IDs.

### Is "rootless Docker" the same as running containers with `USER` non-root?
No. `USER` controls the UID of the process inside the container, while the daemon and container runtime still run as root. Rootless mode removes root from the host side too. The two are complementary.

## Sources
- Asked in: https://adhdecode.com/interviews/docker/rootless-containers-and-userns/ ; https://www.secondtalent.com/interview-guide/docker/ ; https://www.dataquest.io/blog/docker-interview-questions-and-answers
- https://docs.docker.com/engine/security/rootless/
- https://docs.docker.com/engine/security/rootless/tips/
- https://docs.docker.com/engine/security/rootless/troubleshoot/
- https://man7.org/linux/man-pages/man7/user_namespaces.7.html
- https://docs.docker.com/engine/security/userns-remap/
