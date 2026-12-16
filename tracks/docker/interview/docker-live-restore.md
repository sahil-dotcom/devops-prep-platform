---
id: docker-live-restore
track: docker
level: senior
title: "Patch `dockerd` on 300 hosts with long-lived containers and no maintenance window. How?"
---
You need to patch `dockerd` on 300 hosts that run long-lived stateful containers, and there is no maintenance window. How do you do it without restarting the containers?

## Key points
- By default, running containers are stopped when the daemon stops.
- `"live-restore": true` keeps containers running while the daemon is down; it can be enabled with a reload (`SIGHUP`), no restart.
- It only covers patch releases (`YY.MM.x`); a major `YY.MM` upgrade may not restore the containers.
- Containers are restored only if daemon options such as the bridge IP and storage driver did not change.
- While the daemon is down, container output fills a 64K FIFO, and a full buffer blocks the container's writes until the daemon is back.
- It applies to standalone containers, not Swarm services; and an option set both as a flag and in `daemon.json` stops the daemon starting.

## Model answer
Normally, stopping `dockerd` stops every container on the host, which is exactly what we cannot do. The feature for this is live-restore. With `"live-restore": true` in `daemon.json`, the daemon can stop and start again while containers keep running, and on start it reconnects to them. It is one of the settings that can be applied with `systemctl reload docker` or a `SIGHUP`, so turning it on does not itself need a restart.

It has limits, and I would plan around them. It only supports patch upgrades within one release, `YY.MM.x` to a later `YY.MM.y`; across a major `YY.MM` version, the daemon may not reconnect. Daemon options that affect containers, such as the bridge IP or storage driver, must not change in the same step, or containers are not restored. While the daemon is down, each container's stdout and stderr go into a 64 KB pipe; if the daemon is down long enough for that to fill, a chatty container blocks on its next log write. So the daemon restart has to be quick. And it does not apply to Swarm services.

The rollout across 300 hosts would be a normal careful fleet change. First, make sure every host has live-restore enabled and reloaded, and verify with `docker info`, which shows `Live Restore Enabled: true`. Push config through the same tool for all hosts, and do not set an option both as a flag in the systemd unit and in `daemon.json`, because then the daemon refuses to start. Then upgrade a few canary hosts, check that containers survived with the same start times and that `docker ps`, logs and networking work, then roll in batches with a health gate between them. A host that fails goes out of service and is drained, not patched in place.

## Follow-ups
### What happens to published ports and embedded DNS for those containers while `dockerd` is down?
The kernel's NAT rules stay in place, so iptables-forwarded traffic keeps flowing, but anything the daemon serves itself, such as `docker-proxy` for loopback connections and the embedded DNS server, is unavailable until it comes back. Keep the restart short.

### Why does Kubernetes not need this?
The kubelet talks to containerd directly, and containerd's shims keep containers running when containerd restarts. Node upgrades are also usually done by draining and replacing nodes rather than patching in place.

## Sources
- Asked in: https://dev.to/opssquad_ai/docker-interview-questions-master-your-next-devops-role-bfn ; https://github.com/bregman-arie/devops-exercises/blob/master/topics/containers/README.md
- https://docs.docker.com/engine/daemon/live-restore/
- https://docs.docker.com/reference/cli/dockerd/
- https://github.com/containerd/containerd/blob/main/docs/runtime-v2.md
