---
id: docker-host-network
track: docker
level: intermediate
title: "A teammate proposes `--network host` to fix UDP throughput. What do you gain and give up?"
---
A latency-sensitive UDP service loses throughput through the default bridge, and a teammate proposes `--network host`. What do you gain, and what do you give up?

## Key points
- Host mode shares the host's network namespace; the container gets no IP address of its own.
- The gain: no NAT, no veth hop and no userland proxy per published port, so less overhead per packet.
- `-p`, `-P` and the other publish flags are ignored with a warning.
- Ports are the host's ports, so only one container can bind a given port per host, and it can collide with host services.
- It removes network isolation between the container and the host, and it cannot be combined with `userns-remap`.
- Host mode is supported on Linux Docker Engine, and on Docker Desktop only from 4.34 as an opt-in setting.

## Model answer
In bridge mode, each packet travels through a veth pair to the bridge, then through NAT rules, and for published ports possibly through `docker-proxy`. For high packet rates, especially small UDP packets, that per-packet work and conntrack tracking add up. Host mode removes all of it: the container shares the host's network namespace, it binds directly on the host's interfaces, and packets take the same path as any host process. So the teammate is right that it is usually faster.

What you give up is isolation and flexibility. The container has no IP address of its own and sees all host interfaces. `-p` and `-P` are ignored with a warning, because there is nothing to map: the app's ports are the host's ports. Only one container per host can use a port, and it can clash with host services, which limits how many replicas you can pack on a host. A compromised container can listen on any port and talk to services bound to the host's loopback, such as local admin interfaces, which bridge mode would have kept out of reach. It also cannot be combined with `userns-remap`. And it is a Linux feature: on Docker Desktop it is only an opt-in setting from 4.34.

I would measure first, to confirm the bridge is the bottleneck and not the app or conntrack. If it is, host mode is reasonable for a dedicated, trusted service, with the port documented and the service the only one using it on those hosts. Alternatives worth weighing are `macvlan` or `ipvlan`, which give the container its own address on the physical network without NAT, and raising conntrack limits or disabling `userland-proxy` if those are the real cost.

## Follow-ups
### What is the Kubernetes equivalent, and what does `hostNetwork: true` cost you there?
`hostNetwork: true` on a Pod. You lose the Pod IP, so ports collide per node and the scheduler must spread replicas, and NetworkPolicies no longer apply in the usual way. Pod Security Standards forbid it in the baseline and restricted levels.

### What is `docker-proxy`, and when is it used?
A userland process Docker starts for each published port to handle cases iptables cannot, such as connections from the host to its own loopback. It can be turned off with `"userland-proxy": false`.

## Sources
- Asked in: https://adhdecode.com/interviews/docker/docker-networking-modes-internals/ ; https://dev.to/opssquad_ai/docker-interview-questions-master-your-next-devops-role-bfn ; https://github.com/bregman-arie/devops-exercises/blob/master/topics/containers/README.md
- https://docs.docker.com/engine/network/drivers/host/
- https://docs.docker.com/engine/network/
- https://docs.docker.com/engine/security/userns-remap/
- https://kubernetes.io/docs/concepts/security/pod-security-standards/
