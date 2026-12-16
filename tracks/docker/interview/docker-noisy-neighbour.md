---
id: docker-noisy-neighbour
track: docker
level: beginner
title: "One container is slowing down a shared host. How do you find it without restarting anything?"
---
One container on a shared host is slowing everything else down. How do you find which one, and what it is doing, without restarting anything?

## Key points
- `docker stats` streams CPU %, memory use and limit, network I/O, block I/O and PIDs per container; `--no-stream` prints one sample.
- The memory figure in `docker stats` subtracts page cache, so it differs from the raw cgroup numbers.
- A high PIDS count points to something creating many processes or threads.
- `docker top <name>` lists the container's processes as the host sees them, without needing tools in the image.
- `docker exec` runs a command inside the running container, but only an executable; chained commands need `sh -c "..."`.
- The container's cgroup directory, such as `/sys/fs/cgroup/system.slice/docker-<id>.scope/`, has the raw `memory.*`, `cpu.*` and `io.*` files.

## Model answer
I start broad and narrow down, without touching the containers. `docker stats --no-stream` gives one line per container with CPU, memory against its limit, network and block I/O, and the number of PIDs. Sorting that by CPU or block I/O usually names the culprit in seconds. I keep in mind that its memory number subtracts file cache, so a container doing a lot of file I/O can look smaller than the kernel's own count.

Then I look at what that container is doing. `docker top <name>` shows its processes with host PIDs, which works even when the image has no `ps`. A large PIDS count with only a few processes means many threads, or a fork bomb. If the image has a shell, `docker exec -it <name> sh` lets me look inside; `docker exec` only runs an executable, so anything with pipes needs `sh -c "..."`. The app's own logs and metrics endpoint often explain the load: a batch job, a retry storm, a cache that stopped working.

For exact numbers I read the cgroup files directly. With cgroup v2 and the systemd driver, they are under `/sys/fs/cgroup/system.slice/docker-<id>.scope/`: `cpu.stat` for CPU time and throttling, `memory.current` and `memory.stat` for memory, `io.stat` for disk I/O per device. Disk I/O is the one people miss, because a container can saturate the disk while its CPU looks low.

Once I know which and why, I contain it live with `docker update`, which changes limits such as `--cpus` and `--memory` on a running container, and afterwards I make sure every container on a shared host has limits set from the start.

## Follow-ups
### The image has no shell, so `docker exec sh` fails. How do you look inside?
Use host tools in the container's namespaces: get the PID from `docker inspect --format '{{.State.Pid}}'` and use `nsenter -t <pid> -n -p` to run host tools there, or run a tools container with `--pid container:<name> --network container:<name>`. `docker debug` does the same with a toolbox.

### Why can a container with low CPU still slow the host down?
It may be saturating disk I/O, filling memory so the host swaps or evicts page cache, or using up a shared resource such as conntrack entries or PIDs. CPU is only one of the limits.

## Sources
- Asked in: https://www.adaface.com/pl/blog/docker-interview-questions ; https://linuxhandbook.com/docker-interview-questions/
- https://docs.docker.com/reference/cli/docker/container/stats/
- https://docs.docker.com/reference/cli/docker/container/exec/
- https://docs.docker.com/reference/cli/docker/container/top/
- https://docs.docker.com/engine/containers/runmetrics/
- https://docs.docker.com/reference/cli/docker/container/update/
