---
id: docker-debug-distroless
track: docker
level: senior
title: "A distroless service gets connection resets. The image has no shell or tools. How do you debug it?"
---
A distroless Go service in production gets intermittent connection resets to a downstream service. The image has no shell, no `curl` and no `tcpdump`. How do you debug it without rebuilding the image?

## Key points
- The container's processes are ordinary host processes: get the host PID from `docker inspect --format '{{.State.Pid}}'`.
- `nsenter -t <pid> -n` runs host tools such as `tcpdump`, `ss` and `ip` inside the container's network namespace.
- Or run a tools container that joins the target's namespaces: `--network container:<name>` and `--pid container:<name>`.
- In `container:` network mode, flags such as `--dns`, `-p` and `--hostname` are not allowed, because the network stack belongs to the target.
- `docker debug` opens a shell with a toolbox into slim images without changing them.
- In Kubernetes, `kubectl debug` adds an ephemeral container, which needs `patch` on `pods/ephemeralcontainers`.

## Model answer
A distroless image has no tools, but the container is still just processes in namespaces on the host. So I bring tools from outside instead of putting them in the image.

On a Docker host, the most direct way is `nsenter`. I get the container's main process ID with `docker inspect --format '{{.State.Pid}}' <name>`, then `nsenter -t <pid> -n tcpdump -i eth0 -w /tmp/resets.pcap host <downstream>` runs the host's `tcpdump` inside the container's network namespace. It sees exactly the container's traffic, and the image is untouched. `nsenter -t <pid> -n ss -tanpi` shows the container's sockets and their state, which helps with resets: a pile-up of connections in `TIME_WAIT` or `CLOSE_WAIT`, or retransmits.

Without host access, I start a tools container that shares the target's namespaces: `docker run --rm -it --network container:<name> --pid container:<name> nicolaka/netshoot`. It sees the same interfaces and the same process list. In that mode, network flags such as `--dns`, `-p` and `--hostname` are not allowed, because the network stack is the target's. `docker debug <name>` does a similar thing with Docker's own toolbox and a shell, without modifying the image, though changes it makes to files on a running container are visible to it.

In Kubernetes, `kubectl debug -it <pod> --image=nicolaka/netshoot --target=<container>` adds an ephemeral container to the running Pod, sharing its network and, with `--target`, its process namespace. It needs `patch` on `pods/ephemeralcontainers`, which the default edit and admin roles do not include, so it is a deliberate permission.

As for the resets themselves, the capture usually tells the story: an idle-timeout mismatch where a load balancer or NAT drops idle connections the client's pool still reuses, conntrack table exhaustion on the host, or the downstream closing connections under load. The fix is often an idle timeout in the client's connection pool shorter than the one in between.

## Follow-ups
### The debug container needs `NET_RAW` to capture packets. How do you keep that from becoming a standing privilege?
Grant it only to the short-lived debug container or the `nsenter` session, never to the app, and gate who can create debug containers with RBAC, ideally through a time-limited, audited access request.

### Why not just build a debug variant of the image with a shell?
It is a different image from the one misbehaving, so it may not reproduce the problem, and debug variants tend to leak into production. Bringing tools from outside debugs exactly what is running.

## Sources
- Asked in: https://adhdecode.com/interviews/docker/docker-networking-modes-internals/ ; https://kodekloud.com/blog/docker-interview-questions/ ; https://www.adaface.com/pl/blog/docker-interview-questions
- https://github.com/moby/moby/blob/master/api/swagger.yaml
- https://man7.org/linux/man-pages/man1/nsenter.1.html
- https://docs.docker.com/engine/network/
- https://docs.docker.com/reference/cli/docker/container/run/
- https://docs.docker.com/reference/cli/docker/debug/
- https://kubernetes.io/docs/concepts/workloads/pods/ephemeral-containers/
