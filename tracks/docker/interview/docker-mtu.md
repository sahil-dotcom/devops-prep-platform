---
id: docker-mtu
track: docker
level: intermediate
title: "Behind a VPN, containers fetch small responses but large downloads hang. What do you suspect?"
---
On hosts that sit behind a VPN tunnel, containers can `curl` small endpoints, but large downloads and some TLS handshakes hang. The host itself is fine. What do you suspect, and how do you confirm and fix it?

## Key points
- The symptom, small packets pass while full-size ones vanish, points to an MTU mismatch.
- The default bridge's MTU comes from the daemon's `mtu` setting, default 1500, not from the host's uplink or tunnel.
- If the tunnel's MTU is smaller and ICMP "fragmentation needed" messages are dropped, large packets disappear silently.
- Confirm with `nsenter -t <pid> -n ip link` for the container's MTU, and a ping with don't-fragment set at the full size.
- Fix the default bridge with `"mtu"` in `daemon.json`, which needs a daemon restart and applies to every container on it.
- A user-defined bridge sets its own MTU with `-o com.docker.network.driver.mtu=1400` at `docker network create`.

## Model answer
"Small requests work, big ones hang" is the classic sign of an MTU problem. Small packets fit through every link. Large ones are the size of the container's MTU, and if a link on the path, here the VPN tunnel, has a smaller MTU, they cannot pass whole. Normally the router sends back an ICMP "fragmentation needed" message and TCP lowers its packet size. If that ICMP is filtered somewhere, the large packets are dropped without any error, and the connection just stalls. TLS handshakes hang because the server's certificate chain is sent in large packets.

The host is fine because its own interfaces know the tunnel's MTU. Containers do not: Docker's default bridge uses the daemon's `mtu` setting, 1500 by default, whatever the host uplink is.

To confirm, I compare the MTUs. On the host, `ip link` shows the tunnel interface, say 1400. In the container's network namespace, `nsenter -t $(docker inspect -f '{{.State.Pid}}' <name>) -n ip link` shows `eth0` at 1500. Then a ping with don't-fragment set shows where the limit is: `ping -M do -s 1372 <remote>` works and `ping -M do -s 1472 <remote>` fails. The size is the MTU minus 28 bytes of IP and ICMP headers.

The fix is to make containers use an MTU that fits through the tunnel. For the default bridge, set `"mtu": 1400` in `daemon.json` and restart the daemon; it affects every container on that bridge. For user-defined networks, the MTU is a network option: `docker network create -o com.docker.network.driver.mtu=1400 appnet`, which is less disruptive because it changes only that network. MSS clamping on the tunnel is an alternative fix on the network side.

## Follow-ups
### Containers cannot reach a service at `172.17.x.x` in your VPC. Why, and which daemon setting fixes it?
Docker's default bridge uses `172.17.0.0/16`, so traffic for that range is routed to the local bridge instead of the VPC. Change the default bridge with `bip` and the pools for new networks with `default-address-pools` in `daemon.json`, to a range that does not overlap.

### Why does this often show up only in some clouds or overlay networks?
Any encapsulation, such as VXLAN, IPsec or WireGuard, adds headers and lowers the usable MTU. Overlay networks and many cloud networks therefore run below 1500.

## Sources
- Asked in: https://www.adaface.com/pl/blog/docker-interview-questions ; https://dev.to/opssquad_ai/docker-interview-questions-master-your-next-devops-role-bfn
- https://docs.docker.com/reference/cli/dockerd/
- https://docs.docker.com/engine/network/drivers/bridge/
- https://man7.org/linux/man-pages/man1/nsenter.1.html
- Unverified: the path MTU mechanism (dropped ICMP "fragmentation needed") is general networking knowledge, not checked against a primary source in the research.
