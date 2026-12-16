---
id: docker-firewall-bypass
track: docker
level: intermediate
title: "Redis is reachable from the internet although ufw denies all incoming traffic. How?"
---
A penetration test finds Redis on port 6379 reachable from the internet, although `ufw` denies all incoming traffic on the host. How did that happen, and how do you lock it down?

## Key points
- Published ports bind to all host addresses by default, so they are reachable from outside the host.
- Docker routes published traffic with DNAT in the `nat` table, so it is forwarded to the container and never passes ufw's `INPUT` rules.
- Your own filters go in the `DOCKER-USER` chain, which runs before Docker's own forwarding rules.
- `DOCKER-USER` sees packets after DNAT, so matching the original destination port needs the `conntrack` match.
- Setting `"iptables": false` is usually the wrong fix: containers lose masquerading and networking breaks in other ways.
- The cleanest fix is to not publish internal services at all, or to bind them to `127.0.0.1`.

## Model answer
The container was started with `-p 6379:6379`. With no address, Docker publishes on all host addresses, so the port is open to anyone who can reach the host. That alone would be fine if the firewall stopped it, but it does not, because of where Docker's rules sit.

ufw filters traffic in the `INPUT` chain, which handles packets addressed to the host itself. Docker handles published ports in the `nat` table: an incoming packet for port 6379 is rewritten (DNAT) to the container's IP in `PREROUTING`, before filtering. From then on it is a packet being forwarded to another address, so it goes through the `FORWARD` chain, where Docker's own rules accept it. It never reaches `INPUT`, so ufw's "deny incoming" never sees it. That is documented behaviour, not a bug.

To lock it down, in order of preference: first, do not publish Redis at all. If only other containers use it, put them on the same user-defined network and they reach it by name with no `-p`. Second, if the host itself needs it, bind to loopback: `-p 127.0.0.1:6379:6379`. Third, if it must be reachable from some networks, filter in the `DOCKER-USER` chain, which Docker creates for exactly this and evaluates before its own rules, for example `iptables -I DOCKER-USER -i eth0 ! -s 10.0.0.0/8 -j DROP`. Because the packet has already been DNATed there, matching the original port needs `-m conntrack --ctorigdstport 6379`.

What I would not do is set `"iptables": false` in `daemon.json`. Docker then stops managing rules at all, containers lose outbound NAT, and you take on maintaining all of it by hand. And Redis itself should require a password and not be exposed to the internet even with a firewall.

## Follow-ups
### On firewalld hosts, what zone does Docker create, and what does that mean for your rules?
Docker puts its bridge interfaces in a `docker` zone that accepts traffic, and its forwarding rules still bypass the zones that apply to the host's public interface. Filtering published ports still belongs in `DOCKER-USER` or in the policy for forwarded traffic, not in the public zone.

### How would you check every host for this, not just this one?
List published ports bound to all addresses, for example `docker ps --format '{{.Names}} {{.Ports}}'` and look for `0.0.0.0:` or `[::]:`, across the fleet, and scan the hosts from outside with a port scanner.

## Sources
- Asked in: https://adhdecode.com/interviews/docker/docker-networking-modes-internals/ ; https://www.secondtalent.com/interview-guide/docker/ ; https://www.adaface.com/pl/blog/docker-interview-questions
- https://docs.docker.com/engine/network/port-publishing/
- https://docs.docker.com/engine/network/packet-filtering-firewalls/
- https://docs.docker.com/engine/network/firewall-iptables/
