---
id: docker-read-only-rootfs
track: docker
level: senior
title: "A read-only, non-root, no-escalation mandate crashes half the services. How do you roll it out?"
---
Security now requires every service to run with a read-only root filesystem, as non-root, and with no privilege escalation. Half the services crash on the first deploy. How do you roll this out without an outage?

## Key points
- `--read-only` mounts the container's root filesystem read-only, so writes succeed only on mounted volumes and tmpfs.
- Give scratch paths such as `/tmp`, `/var/run` and cache directories a `--tmpfs` mount, and real state a volume.
- Find who writes before you enforce: `docker ps --size` shows each container's writable-layer size, and `docker diff` lists changed files.
- Data in the writable layer is lost when the container is removed anyway, so anything worth keeping already belongs in a volume.
- `--security-opt no-new-privileges` blocks gaining privileges through setuid binaries; in Kubernetes, `allowPrivilegeEscalation: false`.
- Roll out in stages: audit, fix images, enforce in staging, then enforce in production with an exception process.

## Model answer
The crashes are expected: most images were never tested with these settings, and enforcing all three at once on everything finds every problem at the same time. I would turn it into a staged rollout.

First, audit without enforcing. `docker ps --size` shows how much each running container has written to its writable layer; a non-zero size means it writes to the root filesystem. `docker diff <name>` lists exactly which files changed: typically `/tmp`, PID files in `/var/run`, caches, or logs written to files. I also check which images run as root: `docker inspect --format '{{.Config.User}}'` is empty for root.

Second, fix the images and the run configuration per service. Scratch paths get a `--tmpfs` mount, such as `--tmpfs /tmp --tmpfs /var/run`, so they stay writable but in memory. Anything that must survive goes in a volume, which it should have anyway, because the writable layer disappears when the container is removed. For non-root, the Dockerfile gets a `USER` with a fixed UID, and files the app writes are owned by that UID. Ports below 1024 move to higher ports with publishing. `no-new-privileges` rarely breaks anything except images that rely on setuid tools such as `sudo` at runtime, which is the point.

Third, enforce in staging with the full set, `--read-only --tmpfs ... --user 10001 --security-opt no-new-privileges`, or in Kubernetes `readOnlyRootFilesystem: true`, `runAsNonRoot: true` and `allowPrivilegeEscalation: false`, then roll to production service by service. In Kubernetes, admission control such as Pod Security Admission in `restricted` mode or Kyverno makes it a policy, first in audit or warn mode, then enforce. A time-boxed exception process keeps the few hard cases from blocking everyone.

## Follow-ups
### An app writes its PID file to `/var/run` and you cannot change the code. What do you do?
Mount a tmpfs at `/var/run`, or an `emptyDir` in Kubernetes, owned by the app's user. The path stays writable, the rest of the filesystem stays read-only, and the code is unchanged.

### Why does `runAsNonRoot` alone fail for some images that do have a non-root user?
If the image sets `USER appuser` by name, the kubelet cannot verify it is non-root without a numeric UID and refuses to start the container. Use a numeric `USER 10001`, or set `runAsUser`.

## Sources
- Asked in: https://www.secondtalent.com/interview-guide/docker/ ; https://kodekloud.com/blog/docker-interview-questions/
- https://docs.docker.com/reference/cli/docker/container/run/
- https://docs.docker.com/engine/storage/drivers/
- https://docs.docker.com/reference/cli/docker/container/diff/
- https://kubernetes.io/docs/tasks/configure-pod-container/security-context/
- https://kubernetes.io/docs/concepts/security/pod-security-standards/
