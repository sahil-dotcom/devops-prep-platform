---
id: docker-cpu-throttling
track: docker
level: intermediate
title: "p99 latency spikes, but the container uses only 60% of its CPU limit. What is going on?"
---
A service's p99 latency spikes every few seconds, but `docker stats` shows it using only 60% of its `--cpus=2`. What is going on, and how do you prove it?

## Key points
- `--cpus` is CFS bandwidth control: a quota of CPU time per period, by default 100 ms, so `--cpus=2` is 200 ms per 100 ms.
- On cgroup v2 this is `cpu.max` (`$MAX $PERIOD`); the group may use up to MAX in each PERIOD and then waits.
- A multi-threaded process can burn its whole quota early in a period and be throttled for the rest, while the average looks low.
- `nr_throttled` and `throttled_usec` in the container's `cpu.stat` show throttling caused by its own limit.
- `--cpu-shares` is a relative weight that only matters under contention, and `--cpuset-cpus` pins specific cores.
- Runtimes that size thread pools from the host's CPU count oversubscribe the quota; set the pool size, or use `automaxprocs` for Go.

## Model answer
`--cpus=2` does not give the container two cores. It gives it a budget of CPU time per scheduling period: by default the period is 100 ms, so the container may use 200 ms of CPU time in each 100 ms window, spread over any number of cores. On cgroup v2 that is the `cpu.max` file, here `200000 100000`.

The trap is how that budget is spent. Say the app has 16 threads on a 16-core host and a burst of requests arrives. All 16 threads run at once and use the 200 ms budget in about 12 ms. For the remaining 88 ms of the period, the kernel throttles the whole container: nothing in it runs. Requests that arrive in that window wait, and that is the p99 spike. Averaged over a second, usage is only 60% of the limit, which is what `docker stats` shows, so the averages hide it.

To prove it I read the container's `cpu.stat` under its cgroup directory, for example `/sys/fs/cgroup/system.slice/docker-<id>.scope/cpu.stat`. `nr_periods` counts periods, `nr_throttled` counts periods in which it hit the limit, and `throttled_usec` is the total time throttled. If `nr_throttled` grows steadily under normal load, the limit is the cause. Kubernetes enforces CPU limits the same way, and cAdvisor exposes the same counters as `container_cpu_cfs_throttled_periods_total`.

Fixes, roughly in order: size thread pools and `GOMAXPROCS` to the quota rather than the host's core count, for example with `automaxprocs` 1.5.1 or later for Go, and use a runtime that reads cgroup limits; raise the limit to cover real bursts; or, where the service is trusted, rely on `--cpu-shares` (a relative weight that only matters under contention) instead of a hard quota, so it can burst into idle CPU. `--cpuset-cpus` is a separate tool, for pinning to cores.

## Follow-ups
### Would you remove CPU limits altogether? What do you lose?
You gain bursting into idle CPU and no throttling, but lose protection against one container starving its neighbours, and capacity becomes harder to predict. Many teams set CPU requests (shares) for fairness and leave limits off only for well-behaved services.

### Why does a shorter CFS period sometimes help?
With a shorter period, the throttled gap after a burst is shorter, so the worst-case wait shrinks, at the cost of more scheduler overhead. Docker exposes it as `--cpu-period`.

## Sources
- Asked in: https://www.adaface.com/pl/blog/docker-interview-questions
- https://docs.docker.com/engine/containers/resource_constraints/
- https://docs.kernel.org/admin-guide/cgroup-v2.html
- https://docs.docker.com/engine/containers/runmetrics/
- https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/
- https://kubernetes.io/docs/concepts/architecture/cgroups/
