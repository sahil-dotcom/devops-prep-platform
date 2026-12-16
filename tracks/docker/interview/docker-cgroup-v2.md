---
id: docker-cgroup-v2
track: docker
level: senior
title: "The fleet moves from cgroup v1 to cgroup v2. What can break, and what do you check first?"
---
Your fleet is moving from an OS image with cgroup v1 to one with cgroup v2. What can break, and what do you check before the rollout?

## Key points
- cgroup v1 is deprecated: Docker deprecated it in v29.0, and from Kubernetes v1.35 the kubelet refuses to start on v1 by default.
- Check the version with `stat -fc %T /sys/fs/cgroup/`: `cgroup2fs` means v2.
- Paths change to one unified tree, such as `/sys/fs/cgroup/system.slice/docker-<id>.scope/`, so scripts reading v1 paths break.
- File names and semantics change: `memory.max`, `memory.high`, `cpu.max` and `cpu.weight` replace the v1 files.
- Old runtimes misread v2 limits: upgrade to JDK 8u372, 11.0.16 or 15+, `automaxprocs` 1.5.1+, and cAdvisor 0.43.0+.
- Kubernetes on v2 needs kernel 5.8+, containerd 1.4+, and the systemd cgroup driver for both kubelet and runtime.

## Model answer
cgroup v2 replaces v1's separate hierarchies per controller with one unified tree, and v1 is on its way out: Docker deprecated it in v29.0, and Kubernetes v1.35 made the kubelet refuse to start on v1 unless told otherwise. So the move is necessary, and the risk is in everything that assumed v1.

What breaks, by category. First, anything reading cgroup files directly. Monitoring scripts and agents that read `/sys/fs/cgroup/memory/docker/<id>/memory.usage_in_bytes` find nothing, because on v2 with the systemd driver it is `/sys/fs/cgroup/system.slice/docker-<id>.scope/memory.current`. The files and their meaning change too: `memory.max` and `memory.high` instead of `memory.limit_in_bytes`, `cpu.max` instead of the quota and period files, and `cpu.weight`, default 100, instead of `cpu.shares`, default 1024.

Second, runtimes that size themselves from cgroup limits. Old JVMs only understand v1, so on v2 they see no limit, size the heap and thread pools from the host's memory and CPUs, and get OOM-killed. That needs JDK 8u372, 11.0.16, 15 or later. Go services using `automaxprocs` need 1.5.1 or later, and cAdvisor needs 0.43.0 or later, otherwise container metrics disappear.

Third, the platform: for Kubernetes, kernel 5.8 or later, containerd 1.4 or later, and the systemd cgroup driver on both the kubelet and the runtime, which must match.

Before rollout I would check each host with `stat -fc %T /sys/fs/cgroup/`, where `cgroup2fs` means v2, inventory JDK and agent versions across images, search our own tooling for v1 paths, and run a canary group of nodes on the new image with dashboards compared side by side, watching for OOM kills and missing metrics.

## Follow-ups
### Rootless Docker users say `--memory` is ignored on the old hosts. Why, and does the move to v2 fix it?
Rootless Docker can only apply limits through cgroup v2 with systemd delegation, so on v1 hosts limits are ignored. The move fixes it if systemd delegates the needed controllers to the user; by default only memory and pids are, so CPU and I/O delegation need configuring.

### What does v2 add that v1 lacked?
Pressure stall information (`memory.pressure`, `cpu.pressure`, `io.pressure`), the `memory.high` soft limit with throttling, safer delegation to unprivileged users, and better accounting of writeback I/O to the right cgroup.

## Sources
- Asked in: https://www.secondtalent.com/interview-guide/docker/ ; https://www.adaface.com/pl/blog/docker-interview-questions
- https://docs.docker.com/engine/deprecated/
- https://kubernetes.io/docs/concepts/architecture/cgroups/
- https://docs.docker.com/engine/containers/runmetrics/
- https://docs.kernel.org/admin-guide/cgroup-v2.html
- https://docs.docker.com/engine/security/rootless/tips/
