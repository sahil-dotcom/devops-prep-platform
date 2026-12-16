---
id: docker-jvm-oom
track: docker
level: intermediate
title: "A Java service with `-Xmx512m` under a 1 GB limit is killed with exit code 137. Why?"
---
A Java service runs with `-m 1g` and `-Xmx512m`, yet it is killed with exit code 137 several times a day. The heap never looks full in the app's metrics. Walk me through what is happening and how you fix it.

## Key points
- Confirm the kill first: `docker inspect` shows `OOMKilled: true`, and `docker events` records an `oom` event.
- The limit covers the whole cgroup: when usage reaches `memory.max` and cannot be reclaimed, the kernel OOM-kills inside it.
- `memory.events` in the container's cgroup counts `oom_kill` events.
- JVM memory outside the heap (metaspace, thread stacks, direct buffers, code cache, native allocations) counts against the limit too.
- `--memory-swap` equal to `--memory` means no swap; unset, the container may use as much swap again, if the host has swap.
- Use a JDK that understands cgroup v2 (8u372, 11.0.16, 15 or later) and size with `-XX:MaxRAMPercentage`, not a fixed `-Xmx` guess.

## Model answer
Exit code 137 is 128 + 9, a `SIGKILL`. First I confirm it is the OOM killer and not a stop timeout: `docker inspect --format '{{.State.OOMKilled}}'` shows `true`, `docker events` has an `oom` event, and the container's cgroup file `memory.events` shows the `oom_kill` count going up.

The key is that `-m 1g` limits the whole cgroup, every byte the process uses, while `-Xmx512m` only caps the Java heap. A JVM uses a lot outside the heap: metaspace for classes, a stack for every thread, about 1 MB each by default, the JIT code cache, garbage collector structures, direct `ByteBuffer`s used by Netty and similar libraries, and anything native libraries allocate. A service with a few hundred threads and heavy network I/O can easily spend another 500 MB outside the heap. When the total reaches `memory.max` and the kernel cannot reclaim enough, it kills a process in the cgroup, and the JVM never sees an `OutOfMemoryError`, which is why heap metrics look fine.

To prove it, I turn on Native Memory Tracking with `-XX:NativeMemoryTracking=summary` and run `jcmd <pid> VM.native_memory summary` to see where memory goes, and I watch `memory.current` grow toward the limit.

Then I fix the sizing. Either give the container a real budget, heap plus measured non-heap plus headroom, or let the JVM size itself with `-XX:MaxRAMPercentage=75`, which only works on a JDK that reads cgroup v2 limits, so 8u372, 11.0.16, 15 or later. I also cap the parts that grow: `-XX:MaxDirectMemorySize`, `-XX:MaxMetaspaceSize`, and thread pool sizes. Swap is not the fix: with `--memory-swap` equal to `--memory` there is none, and a JVM that swaps is slow in ways that are harder to see than a kill.

## Follow-ups
### When would you rather have `memory.high` throttling than a `memory.max` kill?
For workloads that can slow down safely, such as batch jobs: above `memory.high` the kernel reclaims hard and throttles the cgroup instead of killing it. For a latency-sensitive service, a clean kill and restart is often better than a slow, half-working process.

### Why is `--oom-kill-disable` dangerous?
Without the OOM killer, a container at its limit just hangs waiting for memory. Without `-m` it is worse: the host itself can run out of memory. Docker only considers it safe together with a memory limit.

## Sources
- Asked in: https://adhdecode.com/interviews/docker/container-resource-limits-and-oom/ ; https://dev.to/opssquad_ai/docker-interview-questions-master-your-next-devops-role-bfn ; https://linuxhandbook.com/docker-interview-questions/
- https://github.com/moby/moby/blob/master/api/swagger.yaml
- https://docs.docker.com/reference/cli/docker/system/events/
- https://docs.kernel.org/admin-guide/cgroup-v2.html
- https://docs.docker.com/engine/containers/resource_constraints/
- https://kubernetes.io/docs/concepts/architecture/cgroups/
- Unverified: the list of JVM memory areas outside the heap, and NMT usage, come from JVM knowledge, not a primary source checked in the research.
