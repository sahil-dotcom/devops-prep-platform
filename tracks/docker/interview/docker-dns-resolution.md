---
id: docker-dns-resolution
track: docker
level: intermediate
title: "After moving to hosts with systemd-resolved, containers cannot resolve external names. Why?"
---
After moving to Ubuntu hosts with systemd-resolved, some containers cannot resolve any external names, although the host resolves fine. How do you debug and fix it?

## Key points
- On the default bridge, a container gets a copy of the host's `/etc/resolv.conf`; on user-defined networks it uses Docker's embedded DNS at `127.0.0.11`.
- With systemd-resolved, the host's resolv.conf points at the stub `127.0.0.53`, which is the host's loopback and not reachable from a container.
- Docker detects the stub and reads `/run/systemd/resolve/resolv.conf` instead, to get the real upstream servers.
- On the default bridge, loopback nameservers are removed; if none are left, Docker falls back to `8.8.8.8` and `8.8.4.4`.
- That fallback fails on networks that block outbound DNS to the internet, or cannot resolve internal names.
- Fix with `dns` in `daemon.json` or `--dns` per container, or move to a user-defined network; `nsenter -t <pid> -n` lets you test with host tools.

## Model answer
First I check which network the failing containers are on, because Docker handles DNS differently. On the default bridge, a container gets a copy of the host's `/etc/resolv.conf`, filtered. On a user-defined network, the container's resolv.conf points at Docker's embedded DNS server, `127.0.0.11`, which answers container names and forwards everything else.

systemd-resolved changes the host's resolv.conf to a single nameserver, `127.0.0.53`, a stub on the host's loopback. Inside a container, `127.0.0.53` means the container's own loopback, where nothing listens. Docker knows this: when it sees only the stub, it reads `/run/systemd/resolve/resolv.conf`, the file with the real upstream servers. But on the default bridge, any loopback nameserver is removed, and if nothing is left, Docker falls back to Google DNS, `8.8.8.8` and `8.8.4.4`. In a corporate network that blocks outbound DNS, or where names must come from internal DNS, those lookups fail or return the wrong answers. That fits "some containers": the ones on the default bridge.

To confirm, I compare views: `docker exec <name> cat /etc/resolv.conf`, and then run host tools inside the container's network namespace with `nsenter -t $(docker inspect -f '{{.State.Pid}}' <name>) -n dig example.com`, against each listed server.

The fix is to tell Docker which servers to use: `"dns": ["10.0.0.2"]` in `daemon.json` for all containers, or `--dns` per container. Moving services to user-defined networks also helps, because the embedded resolver forwards to the host's upstream servers from the host's own namespace, so it can reach them. A detail: `--dns 127.0.0.1` would mean the container's loopback, not the host's.

## Follow-ups
### Lookups work, but some take exactly 5 seconds. What would you look at?
Five seconds is the resolver's default timeout, so one query is being lost and retried. Common causes are a dead first nameserver in the list, parallel A and AAAA queries racing in conntrack, or an `ndots` setting causing extra search-domain lookups that time out.

### Why can containers on a user-defined network find each other by name, but not on the default bridge?
Name resolution of containers is done by the embedded DNS server, which only serves user-defined networks. The default bridge has none, so it only knows names through the legacy `--link`.

## Sources
- Asked in: https://kodekloud.com/blog/docker-interview-questions/ ; https://www.secondtalent.com/interview-guide/docker/ ; https://www.adaface.com/pl/blog/docker-interview-questions
- https://docs.docker.com/engine/network/
- https://github.com/moby/moby/blob/master/daemon/libnetwork/internal/resolvconf/resolvconf_path.go
- https://github.com/moby/moby/blob/master/daemon/libnetwork/internal/resolvconf/resolvconf.go
- https://docs.docker.com/reference/cli/dockerd/
- https://man7.org/linux/man-pages/man1/nsenter.1.html
