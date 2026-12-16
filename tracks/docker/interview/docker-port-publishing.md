---
id: docker-port-publishing
track: docker
level: beginner
title: "\"Port is already allocated\", and a local-only container is reachable from the office. Explain both."
---
`docker run -p 80:8080 web` fails with "port is already allocated". Separately, a colleague's container that should only be reachable from the host can be reached from the office network. Explain both, and how you fix each.

## Key points
- "Port is already allocated" means another container, or a host process, already holds host port 80.
- `docker ps --filter publish=80` finds a container holding it; `ss -ltnp` shows host processes listening on it.
- With no host address, `-p` binds to every host address (`0.0.0.0` and `[::]`), so the port is reachable from the network.
- `-p 127.0.0.1:8080:80` limits it to the host itself, and the daemon's default bind address can be set to loopback.
- Before Engine 28.0, hosts on the same L2 segment could still reach ports published to localhost, so the Engine version matters.
- With `--network host`, `-p` is ignored with a warning, and the container competes directly with host processes for ports.

## Model answer
Both come from how `-p` works. Publishing a port tells Docker to forward a port on the host to a port in the container. Only one thing can own a given host port and address.

For the first error, something already owns host port 80. I look in two places. `docker ps --filter publish=80` shows another container publishing it, often an old copy of the same service that was never removed. `ss -ltnp 'sport = :80'` shows a host process, such as a system nginx or Apache, listening on it. Then I either stop the old owner, or publish the new container on a different host port, `-p 8081:8080`, and put a reverse proxy in front.

The second is a default that surprises people. With no host address in `-p`, Docker binds on all host addresses, IPv4 and IPv6, so `-p 6379:6379` is open to anyone who can reach the host, and Docker's docs call this insecure by default. The fix is to give the address: `-p 127.0.0.1:6379:6379` makes it reachable only from the host. On hosts where nothing should be public by default, the daemon's default bind address can be set to `127.0.0.1` with the `ip` setting. One caveat: before Engine 28.0, machines on the same L2 network could still reach ports published to localhost by routing to the container network, so on old engines I would also upgrade or filter.

Better still, services that only other containers need should not be published at all. Containers on the same user-defined network reach each other by name without any `-p`.

## Follow-ups
### Two teams both want port 443 on the same host. What are your options?
Only one can bind 443 per address. Put one reverse proxy such as Traefik or nginx on 443 that routes by host name to each team's container, or give the host a second IP address and bind each service to its own address.

### What does `EXPOSE` do, if not publish the port?
It is documentation in the image, plus the list that `-P` uses to publish random host ports. On its own it opens nothing.

## Sources
- Asked in: https://kodekloud.com/blog/docker-interview-questions/ ; https://www.secondtalent.com/interview-guide/docker/ ; https://adhdecode.com/interviews/docker/docker-networking-modes-internals/
- https://docs.docker.com/engine/network/port-publishing/
- https://man7.org/linux/man-pages/man8/ss.8.html
- https://docs.docker.com/engine/network/drivers/host/
