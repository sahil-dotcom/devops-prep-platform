# Scenario-based Docker interview questions for senior DevOps engineers

**The question:** Which scenario-based Docker questions do interviewers ask DevOps engineers with 5 to 10 years of experience, from basic to advanced, and what must a correct answer cover according to primary sources? The topics already in `tracks/docker/interview/` are left out: containers vs VMs, layer order and cache, multi-stage builds, PID 1 and signals, secrets in images, volumes and networks basics, Compose limits, base image CVEs, and the Dockerfile walkthrough.

Researched 2026-12-13.

**Method.** I took question wording from public interview write-ups and question lists (KodeKloud, adhdecode, Second Talent, Dataquest, Linux Handbook, Adaface, DEV Community, and the `bregman-arie/devops-exercises` GitHub repo), and cited each page I actually read. Where a source asked a definition ("What is X?"), I rewrote it as a production scenario and quoted the original wording. I checked each key point against a primary source I fetched myself: docs.docker.com, moby / buildkit / containerd / runc source and docs on GitHub, the OCI specs, man7.org, docs.kernel.org, and kubernetes.io. Points I could not trace to one of those are marked **[unverified]**.

**Sources I could not reach.**
- Reddit (r/devops, r/docker): WebFetch is blocked for reddit.com, and search returned no Reddit threads. So no question here cites Reddit.
- Medium / AWS in Plain English ("Docker Interview Scenario Questions" series, "5 Docker Questions I Wasn't Expecting in a Senior DevOps Interview"): HTTP 403 or member-only. Not used.
- undercodetesting.com ("Docker Interview Nightmare"): HTTP 403.
- dev.to/opscanopy ("14 Docker interview questions I actually got asked in 2026") and the grokdevops wiki scenario page: HTTP 404.
- datainterview.com: HTTP 429 (rate limited).
- Glassdoor, LinkedIn and AmbitionBox were not tried, as the brief asked.

## TL;DR

- **Count:** 30 questions: 8 beginner, 11 intermediate, 11 senior.
- **The 5 topics that come up most across the question sources:**
  1. Debugging a container that exits, crashes or misbehaves (exit codes, `inspect`, `logs`, `events`).
  2. Security hardening: non-root, capabilities, seccomp/AppArmor, rootless, the Docker socket.
  3. Networking: name resolution, publishing ports, bridge vs host, firewall interaction.
  4. Resource limits and OOM kills (memory, CPU, cgroups).
  5. Logging drivers and disk-space cleanup on Docker hosts.
- **[unverified] key points:** 6 out of 173.

---

## Beginner

### 1. You run `docker run -d myapp`, get a container ID back, and a second later `docker ps` shows nothing. Walk me through how you find out why.
- **Level:** beginner
- **Asked in:** https://kodekloud.com/blog/docker-interview-questions/ ("Q26. A container exits immediately after you start it. How do you debug it?"); https://www.adaface.com/pl/blog/docker-interview-questions (rewritten from: "If a container isn't working how would you troubleshoot it?"); https://linuxhandbook.com/docker-interview-questions/ (rewritten from: "What methods can you use to debug issues in a Docker container?")
- **Key points:**
  - A container's main process is its `ENTRYPOINT` and/or `CMD` ([source](https://docs.docker.com/engine/containers/multi-service_container/)), and the container is in the `stopped` state once that process has exited ([source](https://github.com/opencontainers/runtime-spec/blob/main/runtime.md)). A command that forks into the background and returns, such as `service nginx start`, therefore stops the container.
  - Read the last run's output with `docker logs`, using `--tail` and `--since` to cut the noise ([source](https://docs.docker.com/reference/cli/docker/container/logs/)).
  - `docker inspect` gives the state record: `ExitCode` ("the last exit code of this container"), `OOMKilled`, and `RestartCount` ([source](https://github.com/moby/moby/blob/master/api/swagger.yaml)).
  - `docker events --since 10m --filter container=<name>` shows the `start`, `die`, `oom`, `kill` and `restart` sequence. Only the last 256 events are kept ([source](https://docs.docker.com/reference/cli/docker/system/events/)).
  - A restart policy can hide the exit by bringing the container back, so check `RestartCount` before deciding it "never started" ([source](https://docs.docker.com/engine/containers/start-containers-automatically/)).
- **Likely follow-up:** The exit code is 0 and the restart policy is `always`. What do you see, and what is the real fix?

### 2. A deploy fails: one service's container exits with 127, another with 126, and a third never starts and `docker run` itself returns 125. What does each code tell you?
- **Level:** beginner
- **Asked in:** https://notes.kodekloud.com/docs/DevOps-Interview-Questions-and-Answers-Scenario-Based-Prep/Docker/Container-Died-with-Exit-Code-137/page.md ("Scenario: one of your containers died, its logs are empty, and `docker ps -a` shows exit code 137."; adapted to other exit codes, since 137 is already covered); https://kodekloud.com/blog/docker-interview-questions/ ("Q26. A container exits immediately after you start it. How do you debug it?"); https://linuxhandbook.com/docker-interview-questions/ (rewritten from: "What command retrieves detailed information about a Docker container?")
- **Key points:**
  - 125 means the error is in the Docker daemon itself, for example a bad flag or a missing image, not in your app ([source](https://docs.docker.com/engine/containers/run/)).
  - 126 means the command was found but cannot be invoked, for example an entrypoint script without execute permission ([source](https://docs.docker.com/engine/containers/run/)).
  - 127 means the command cannot be found, for example a binary missing from a slim image or a wrong path ([source](https://docs.docker.com/engine/containers/run/)).
  - Any other code is the exit code of the container's own command, so read the app's logs ([source](https://docs.docker.com/engine/containers/run/)).
  - "exec format error" is the kernel's `ENOEXEC`: the file is not in a recognised format or is built for the wrong architecture ([source](https://man7.org/linux/man-pages/man2/execve.2.html)).
- **Likely follow-up:** The entrypoint is a shell script that works on your laptop but gives `exec format error` on the server. What two causes would you check?

### 3. Your CI build server reports 100 GB used under `/var/lib/docker`, but `docker ps -a` is empty. Where did the space go and how do you get it back safely?
- **Level:** beginner
- **Asked in:** https://notes.kodekloud.com/docs/DevOps-Interview-Questions-and-Answers-Scenario-Based-Prep/Docker/Why-docker-rm-Doesnt-Free-All-Disk-Space/page.md ("After many runs, the build server shows 100 GB used, but `docker ps -a` returns nothing. Where did the disk space go?"); https://www.secondtalent.com/interview-guide/docker/ ("Which commands free up disk space, and what does each remove?"); https://www.dataquest.io/blog/docker-interview-questions-and-answers ("What is a dangling image, and how do you clean up unused Docker resources?")
- **Key points:**
  - `docker system df` shows space used by images, containers and local volumes, with a RECLAIMABLE column, and `-v` breaks it down per object ([source](https://docs.docker.com/reference/cli/docker/system/df/)).
  - `docker rm` without `-v` leaves the container's anonymous volumes behind, and named volumes are never removed by `rm` ([source](https://docs.docker.com/reference/cli/docker/container/rm/)).
  - `docker image prune` removes only dangling images by default, and `-a` removes every image no container uses ([source](https://docs.docker.com/engine/manage-resources/pruning/)).
  - `docker system prune` does not touch volumes by default. `--volumes` removes unused anonymous volumes, and named ones need `docker volume prune --all` ([source](https://docs.docker.com/engine/manage-resources/pruning/)).
  - Build cache is separate: `docker buildx prune`, with filters such as `until=24h` for a scheduled cleanup ([source](https://docs.docker.com/engine/manage-resources/pruning/)).
  - `/var/lib/docker` is only the default `data-root`, so it can be moved to its own disk to protect the root filesystem ([source](https://docs.docker.com/reference/cli/dockerd/)).
- **Likely follow-up:** Which of these commands would you never run on a host that runs a database container, and why?

### 4. At 3 a.m. the root disk on a Docker host hits 98%. One chatty container has a 40 GB log file. What do you do now, and what do you change so it does not happen again?
- **Level:** beginner
- **Asked in:** https://adhdecode.com/interviews/docker/container-logging-drivers/ ("Your Docker hosts are filling up with logs. Containers generate 50GB/day, consuming all available disk space."); https://www.dataquest.io/blog/docker-interview-questions-and-answers (rewritten from: "How does Docker handle logs, and what are logging drivers?"); https://www.adaface.com/pl/blog/docker-interview-questions ("How do you handle logging in Docker containers, and what are the best practices for collecting, storing, and analyzing container logs?")
- **Key points:**
  - The default driver is `json-file`, and by default it does no log rotation ([source](https://docs.docker.com/engine/logging/configure/)).
  - For `json-file`, `max-size` defaults to unlimited, and `max-file` only takes effect when `max-size` is set ([source](https://docs.docker.com/engine/logging/drivers/json-file/)).
  - Docker recommends the `local` driver, which rotates by default: 20 MB per file, 5 files, compressed, about 100 MB per container ([source](https://docs.docker.com/engine/logging/drivers/local/), [source](https://docs.docker.com/engine/logging/configure/)).
  - `log-opts` in `daemon.json` must be strings, and a change only applies to containers created afterwards, so existing containers must be recreated ([source](https://docs.docker.com/engine/logging/configure/)).
  - `docker inspect --format '{{.LogPath}}'` finds the file behind a container ([source](https://docs.docker.com/reference/cli/docker/inspect/)).
  - With a remote driver, dual logging keeps a local cache so `docker logs` still works (5 files of 20 MB by default) ([source](https://docs.docker.com/engine/logging/dual-logging/)).
- **Likely follow-up:** With a remote driver, the app stalls when the log backend is slow. Why, and what does `mode: non-blocking` trade away?

### 5. After a kernel-patch reboot, half the containers on a host came back and half did not. Nobody changed anything. Why?
- **Level:** beginner
- **Asked in:** https://www.dataquest.io/blog/docker-interview-questions-and-answers (rewritten from: "Can a Docker container restart automatically? What restart policies are available?"); https://github.com/bregman-arie/devops-exercises/blob/master/topics/containers/README.md (rewritten from: "What restart policies are you familiar with?"); https://linuxhandbook.com/docker-interview-questions/ (rewritten from: "Can a Docker container be configured to restart automatically?")
- **Key points:**
  - There are four policies: `no` (the default), `on-failure[:max-retries]`, `always` and `unless-stopped` ([source](https://docs.docker.com/engine/containers/start-containers-automatically/)).
  - On daemon restart, `on-failure` does not restart the container, `always` restarts it even if it was stopped by hand, and `unless-stopped` leaves stopped containers stopped ([source](https://docs.docker.com/engine/containers/start-containers-automatically/)).
  - A policy only takes effect once the container has been up for at least 10 seconds, which stops a broken container from looping ([source](https://docs.docker.com/engine/containers/start-containers-automatically/)).
  - After a manual stop, the policy is ignored until the daemon restarts or someone restarts the container ([source](https://docs.docker.com/engine/containers/start-containers-automatically/)).
  - Restarts back off: the delay starts at 100 ms, doubles each time up to 1 minute, and resets once the container has run for 10 seconds ([source](https://github.com/moby/moby/blob/master/daemon/internal/restartmanager/restartmanager.go)).
- **Likely follow-up:** How does this map to Kubernetes `restartPolicy`, and what is CrashLoopBackOff?

### 6. `docker run -p 80:8080 web` fails with "port is already allocated". Separately, a colleague's container that should only be reachable locally can be reached from the office network. Explain both.
- **Level:** beginner
- **Asked in:** https://kodekloud.com/blog/docker-interview-questions/ (rewritten from: "Q12. What is the difference between `EXPOSE` and publishing a port with `-p`?"); https://www.secondtalent.com/interview-guide/docker/ (rewritten from: "What is the difference between EXPOSE and publishing a port?"); https://adhdecode.com/interviews/docker/docker-networking-modes-internals/ ("You expose port 8080 from Container A using -p 8080:8080.")
- **Key points:**
  - With no host address given, published ports bind to every host address (`0.0.0.0` and `[::]`), and Docker calls this "insecure by default" ([source](https://docs.docker.com/engine/network/port-publishing/)).
  - `-p 127.0.0.1:8080:80` limits access to the Docker host itself, and the daemon's default bind address can be changed to loopback ([source](https://docs.docker.com/engine/network/port-publishing/)).
  - Before Engine 28.0.0, hosts on the same L2 segment could reach ports published to localhost, so the Engine version matters ([source](https://docs.docker.com/engine/network/port-publishing/)).
  - Find what holds the host port with `ss -ltnp`: listening TCP sockets, numeric, with the owning process ([source](https://man7.org/linux/man-pages/man8/ss.8.html)).
  - With `--network host`, `-p` is discarded with a warning, and the container competes directly with host processes for ports ([source](https://docs.docker.com/engine/network/drivers/host/)).
- **Likely follow-up:** Two teams both want port 443 on the same host. What are your options?

### 7. One container on a shared host is slowing everything else down. How do you find which one, and what it is doing, without restarting anything?
- **Level:** beginner
- **Asked in:** https://www.adaface.com/pl/blog/docker-interview-questions ("Let's say you have a Docker container experiencing high CPU usage. How would you diagnose the root cause?" and "Explain how you can monitor the health and performance of your Docker containers in a production environment."); https://linuxhandbook.com/docker-interview-questions/ (rewritten from: "What methods can you use to debug issues in a Docker container?")
- **Key points:**
  - `docker stats` streams CPU %, memory usage and limit, network I/O, block I/O and PIDs per container, and `--no-stream` prints a single sample ([source](https://docs.docker.com/reference/cli/docker/container/stats/)).
  - The CLI's memory figure subtracts cache (`inactive_file` on cgroup v2), so it differs from the raw cgroup number ([source](https://docs.docker.com/reference/cli/docker/container/stats/)).
  - A high PIDS count with few processes in `ps` points to something creating many threads ([source](https://docs.docker.com/reference/cli/docker/container/stats/)).
  - `docker exec` runs only while PID 1 is running and must be given an executable, so chained commands need `sh -c "..."` ([source](https://docs.docker.com/reference/cli/docker/container/exec/)).
  - The container's cgroup directory (for example `/sys/fs/cgroup/system.slice/docker-<id>.scope/` with the systemd driver on cgroup v2) has the raw `memory.*`, `cpu.*` and `io.*` files ([source](https://docs.docker.com/engine/containers/runmetrics/)).
- **Likely follow-up:** The image has no shell, so `docker exec sh` fails. How do you look inside?

### 8. Staging and production both run `myapp:latest`, but they behave differently. How do you prove which image each one is actually running, and how do you stop this from happening?
- **Level:** beginner
- **Asked in:** https://kodekloud.com/blog/docker-interview-questions/ (rewritten from: "Q14. Why is the `latest` tag considered risky?"; also "Q30. A teammate says 'it works in my container but fails in the registry version.' Where do you look?"); https://www.dataquest.io/blog/docker-interview-questions-and-answers (rewritten from: "What is image tagging, and why does it matter in production?")
- **Key points:**
  - With no tag, Docker uses `:latest`, and that is just a tag name, not "the newest" ([source](https://docs.docker.com/reference/cli/docker/image/pull/)).
  - A tag can later point to a different image. Pulling by digest (`image@sha256:...`) pins one exact version ([source](https://docs.docker.com/reference/cli/docker/image/pull/)).
  - A digest is a collision-resistant hash of the content, and clients verify the bytes against it ([source](https://github.com/opencontainers/image-spec/blob/main/descriptor.md)).
  - A multi-platform tag points to an index whose entries are per-platform manifests with their own digests. `docker buildx imagetools inspect` lists them ([source](https://github.com/opencontainers/image-spec/blob/main/image-index.md), [source](https://docs.docker.com/reference/cli/docker/buildx/imagetools/inspect/)).
  - A digest pin gets no updates, security fixes included, so something has to move the pin on purpose ([source](https://docs.docker.com/reference/cli/docker/image/pull/)).
- **Likely follow-up:** A Kubernetes Deployment uses a mutable tag with `imagePullPolicy: IfNotPresent`. What happens when someone re-pushes that tag?

---

## Intermediate

### 9. A Java service runs with `-m 1g` and `-Xmx512m`, yet it is killed with exit code 137 several times a day. Walk me through what is happening.
- **Level:** intermediate
- **Asked in:** https://adhdecode.com/interviews/docker/container-resource-limits-and-oom/ ("Java app in container: `-m 1024m` (1GB limit), JVM arg `-Xmx512m` (512MB heap). App crashes with OOM kill (exit code 137)."); https://dev.to/opssquad_ai/docker-interview-questions-master-your-next-devops-role-bfn (rewritten from: "What is the `--memory-swap` Flag?"); https://linuxhandbook.com/docker-interview-questions/ (rewritten from: "How can you set CPU and memory limits for a Docker container?")
- **Key points:**
  - Confirm it first: `docker inspect` shows `OOMKilled: true`, and `docker events` records an `oom` event ([source](https://github.com/moby/moby/blob/master/api/swagger.yaml), [source](https://docs.docker.com/reference/cli/docker/system/events/)).
  - The limit is for the whole cgroup. When usage reaches `memory.max` and cannot be reclaimed, the OOM killer runs inside the cgroup, and `memory.events` counts `oom_kill` ([source](https://docs.kernel.org/admin-guide/cgroup-v2.html)).
  - JVM memory beyond the heap (metaspace, thread stacks, direct buffers, native allocations) counts against the limit, so heap plus overhead can exceed 1 GB **[unverified]**.
  - `--memory-swap` equal to `--memory` means no swap. Left unset, the container may use as much swap again as its memory limit, if the host has swap ([source](https://docs.docker.com/engine/containers/resource_constraints/)).
  - `--memory-reservation` is only a soft limit under contention, and `--oom-kill-disable` is only safe together with `-m` ([source](https://docs.docker.com/engine/containers/resource_constraints/)).
  - Use JDK builds that understand cgroup v2 (8u372, 11.0.16, 15 and later) ([source](https://kubernetes.io/docs/concepts/architecture/cgroups/)).
- **Likely follow-up:** When would you rather have `memory.high` throttling than a `memory.max` kill?

### 10. A service's p99 latency spikes every few seconds, but `docker stats` shows it using only 60% of its `--cpus=2`. What is going on?
- **Level:** intermediate
- **Asked in:** https://www.adaface.com/pl/blog/docker-interview-questions (rewritten from: "Let's say you have a Docker container experiencing high CPU usage. How would you diagnose the root cause?" and "How do you handle resource constraints in Docker containers, such as CPU and memory limits, and how do you ensure that containers do not consume excessive resources?")
- **Key points:**
  - `--cpus` is CFS bandwidth control: `--cpus=1.5` is a quota of 150000 per 100000 period ([source](https://docs.docker.com/engine/containers/resource_constraints/)).
  - On cgroup v2 this is `cpu.max` (`$MAX $PERIOD`): the group may use up to MAX in each PERIOD. A multi-threaded process can use its whole quota early in a period and then wait for the next one, even though the average looks low ([source](https://docs.kernel.org/admin-guide/cgroup-v2.html)).
  - Check `nr_throttled` and `throttled_usec` in the container's `cpu.stat`. These count only throttling caused by the group's own limit ([source](https://docs.kernel.org/admin-guide/cgroup-v2.html), [source](https://docs.docker.com/engine/containers/runmetrics/)).
  - `--cpu-shares` is a relative weight that only matters under contention, and `--cpuset-cpus` pins specific cores ([source](https://docs.docker.com/engine/containers/resource_constraints/)).
  - Kubernetes CPU limits are enforced the same way, by throttling ([source](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/)).
  - Runtimes that size thread pools from the host's CPU count oversubscribe the quota. Kubernetes' guidance, for example, asks for `automaxprocs` v1.5.1 or later for Go ([source](https://kubernetes.io/docs/concepts/architecture/cgroups/)).
- **Likely follow-up:** Would you remove CPU limits altogether? What do you lose?

### 11. A container has shown `(unhealthy)` for an hour and Docker never restarted it. On another stack, Compose started the app before the database was ready. Explain both and fix them.
- **Level:** intermediate
- **Asked in:** https://adhdecode.com/interviews/docker/docker-health-checks-in-production/ ("Your Kubernetes orchestrator is restarting a container every 90 seconds." and "Your app container starts but the database migration takes 45 seconds to complete."); https://www.dataquest.io/blog/docker-interview-questions-and-answers (rewritten from: "What are health checks in Docker, and how do you configure one?"); https://www.secondtalent.com/interview-guide/docker/ ("How do you make a service wait until its database is ready?")
- **Key points:**
  - `HEALTHCHECK` defaults are `--interval` 30s, `--timeout` 30s, `--start-period` 0s, `--start-interval` 5s and `--retries` 3. Exit 0 means healthy, 1 means unhealthy, and 2 is reserved ([source](https://docs.docker.com/reference/dockerfile/)).
  - A container becomes `unhealthy` only after `retries` failures in a row, and failures during the start period do not count ([source](https://docs.docker.com/reference/dockerfile/), [source](https://github.com/moby/moby/blob/master/daemon/health.go)).
  - When a container turns unhealthy, the daemon only records the status and emits a `health_status` event. Restart policies act on the container exiting ([source](https://github.com/moby/moby/blob/master/daemon/health.go), [source](https://github.com/moby/moby/blob/master/daemon/internal/restartmanager/restartmanager.go)).
  - The probe's output (first 4096 bytes) is kept in the health status and shown by `docker inspect` ([source](https://docs.docker.com/reference/dockerfile/)).
  - By default Compose waits only until a dependency is running. `depends_on` with `condition: service_healthy` waits for its health check to pass ([source](https://docs.docker.com/compose/how-tos/startup-order/)).
  - In Kubernetes, a failed liveness probe restarts the container, a failed readiness probe removes the Pod from Service endpoints, and a startup probe holds both off until the app has started ([source](https://kubernetes.io/docs/concepts/configuration/liveness-readiness-startup-probes/)).
- **Likely follow-up:** Your health check queries the database. What happens to the database when 200 replicas roll out at once?

### 12. After moving to Ubuntu hosts with systemd-resolved, some containers cannot resolve any external names, although the host resolves fine. How do you debug and fix it?
- **Level:** intermediate
- **Asked in:** https://kodekloud.com/blog/docker-interview-questions/ (rewritten from: "Q11. Two containers cannot reach each other by name. What is going on?"); https://www.secondtalent.com/interview-guide/docker/ (rewritten from: "Why can containers find each other by name on one network but not another?"); https://www.adaface.com/pl/blog/docker-interview-questions ("Describe a situation where you had to troubleshoot a complex networking issue between Docker containers.")
- **Key points:**
  - On the default bridge, a container gets a copy of the host's `/etc/resolv.conf`. On user-defined networks it uses Docker's embedded DNS at `127.0.0.11`, which forwards external lookups ([source](https://docs.docker.com/engine/network/)).
  - If the host's resolv.conf lists only `127.0.0.53`, Docker reads `/run/systemd/resolve/resolv.conf` instead, because the stub address is not valid inside the container ([source](https://github.com/moby/moby/blob/master/daemon/libnetwork/internal/resolvconf/resolvconf_path.go)).
  - On the default bridge, loopback nameservers are removed. If none are left, Docker falls back to `8.8.8.8` and `8.8.4.4`, which fail on networks that block outbound DNS ([source](https://github.com/moby/moby/blob/master/daemon/libnetwork/internal/resolvconf/resolvconf.go)).
  - On user-defined networks, the embedded resolver reaches host loopback nameservers from the host's namespace, which is one reason moving to a user-defined network can fix it ([source](https://github.com/moby/moby/blob/master/daemon/libnetwork/internal/resolvconf/resolvconf.go)).
  - Override with `--dns` per container or `dns` in `daemon.json`. `--dns 127.0.0.1` means the container's own loopback ([source](https://docs.docker.com/engine/network/), [source](https://docs.docker.com/reference/cli/dockerd/)).
  - `nsenter -t <pid> -n` runs host tools such as `dig` inside the container's network namespace, to compare its view with the host's ([source](https://man7.org/linux/man-pages/man1/nsenter.1.html)).
- **Likely follow-up:** Lookups work, but some take exactly 5 seconds. What would you look at?

### 13. On hosts that sit behind a VPN tunnel, containers can `curl` small endpoints, but large downloads and some TLS handshakes hang. The host itself is fine. What do you suspect and how do you confirm it?
- **Level:** intermediate
- **Asked in:** https://www.adaface.com/pl/blog/docker-interview-questions (rewritten from: "Describe a situation where you had to troubleshoot a complex networking issue between Docker containers. What steps did you take to diagnose and resolve the problem?"); https://dev.to/opssquad_ai/docker-interview-questions-master-your-next-devops-role-bfn (rewritten from: "Explain Docker Networking and Different Network Types (Bridge, Overlay, Macvlan).")
- **Key points:**
  - The default bridge's MTU comes from the daemon's `mtu` setting (`--mtu`, default 1500), not from the host's uplink ([source](https://docs.docker.com/reference/cli/dockerd/)).
  - A user-defined bridge sets its MTU with the `com.docker.network.driver.mtu` option at `docker network create` ([source](https://docs.docker.com/engine/network/drivers/bridge/)).
  - Default-bridge settings apply to every container on it and are changed outside Docker with a daemon restart, so a per-network fix is less disruptive ([source](https://docs.docker.com/engine/network/drivers/bridge/)).
  - When the container MTU is larger than the tunnel's and ICMP "fragmentation needed" messages are dropped, small packets pass but full-size ones vanish, which matches the symptom **[unverified]**.
  - Confirm from inside the container's network namespace with host tools: `nsenter -t <pid> -n ip link` to see the MTU ([source](https://man7.org/linux/man-pages/man1/nsenter.1.html)).
- **Likely follow-up:** Containers cannot reach a service at `172.17.x.x` in your VPC. Why, and which daemon setting fixes it?

### 14. A penetration test finds Redis on port 6379 reachable from the internet, although `ufw` denies all incoming traffic. How did that happen, and how do you lock it down?
- **Level:** intermediate
- **Asked in:** https://adhdecode.com/interviews/docker/docker-networking-modes-internals/ ("You expose port 8080 from Container A using -p 8080:8080."); https://www.secondtalent.com/interview-guide/docker/ ("What did Docker Engine 28 change about published ports?"); https://www.adaface.com/pl/blog/docker-interview-questions (rewritten from: "Explain the concept of Docker networking. How can containers communicate with each other and with the outside world?")
- **Key points:**
  - Published ports bind to all host addresses by default and are reachable from outside the host ([source](https://docs.docker.com/engine/network/port-publishing/)).
  - Docker routes container traffic in the `nat` table, so packets are diverted before ufw's `INPUT` chain sees them, and ufw rules are in effect ignored for published ports ([source](https://docs.docker.com/engine/network/packet-filtering-firewalls/)).
  - Put your own filters in the `DOCKER-USER` chain, which runs before Docker's chains. For example: `iptables -I DOCKER-USER -i ext_if ! -s 192.0.2.2 -j DROP` ([source](https://docs.docker.com/engine/network/firewall-iptables/)).
  - Packets reach `DOCKER-USER` after DNAT, so matching the original destination port needs `conntrack`, which can cost performance ([source](https://docs.docker.com/engine/network/firewall-iptables/)).
  - `"iptables": false` is usually the wrong fix: containers lose masquerading, and their ports become reachable from the local network ([source](https://docs.docker.com/engine/network/packet-filtering-firewalls/)).
  - The cleanest fix is not to publish internal services at all, or to bind them to `127.0.0.1` ([source](https://docs.docker.com/engine/network/port-publishing/)).
- **Likely follow-up:** On firewalld hosts, what zone does Docker create, and what does that mean for your rules?

### 15. A latency-sensitive UDP service loses throughput through the default bridge, and a teammate proposes `--network host`. What do you gain and what do you give up?
- **Level:** intermediate
- **Asked in:** https://adhdecode.com/interviews/docker/docker-networking-modes-internals/ ("Host network mode: --network host."); https://dev.to/opssquad_ai/docker-interview-questions-master-your-next-devops-role-bfn (rewritten from: "Explain Docker Networking and Different Network Types (Bridge, Overlay, Macvlan)."); https://github.com/bregman-arie/devops-exercises/blob/master/topics/containers/README.md (rewritten from: "What network specification Docker is using and how its implementation is called?")
- **Key points:**
  - Host mode shares the host's network namespace, and the container gets no IP address of its own ([source](https://docs.docker.com/engine/network/drivers/host/)).
  - The gain is no NAT and no userland proxy per published port ([source](https://docs.docker.com/engine/network/drivers/host/)).
  - `-p`, `-P` and the other publish flags are discarded with a warning ([source](https://docs.docker.com/engine/network/drivers/host/)).
  - Ports are the host's ports, so only one container can bind a given port per host ([source](https://docs.docker.com/engine/network/drivers/host/)).
  - It removes network isolation between the container and the host ([source](https://docs.docker.com/engine/network/)), and it cannot be combined with `userns-remap` ([source](https://docs.docker.com/engine/security/userns-remap/)).
  - It is supported on Linux Docker Engine, and on Docker Desktop only from 4.34 as an opt-in setting ([source](https://docs.docker.com/engine/network/drivers/host/)).
- **Likely follow-up:** What is the Kubernetes equivalent, and what does `hostNetwork: true` cost you there?

### 16. On Monday morning, 40% of CI jobs fail on `docker pull` with HTTP 429. What happened and what do you put in place?
- **Level:** intermediate
- **Asked in:** https://adhdecode.com/interviews/docker/registry-mirroring-and-pull-through-cache/ ("Your team pulls images from Docker Hub during CI. Docker Hub rate-limits unauthenticated requests to 100 per 6 hours."); https://github.com/bregman-arie/devops-exercises/blob/master/topics/containers/README.md (rewritten from: "How to configure registries with the containers engine you are using?")
- **Key points:**
  - Unauthenticated pulls are limited to 100 per 6 hours per IPv4 address or IPv6 /64, and authenticated Personal accounts to 200. Runners behind one NAT IP share the anonymous budget ([source](https://docs.docker.com/docker-hub/usage/)).
  - A manifest GET counts as a pull and HEAD does not. The `ratelimit-limit` and `ratelimit-remaining` headers show your budget ([source](https://docs.docker.com/docker-hub/usage/pulls/)).
  - The limit returns 429 with "You have reached your pull rate limit", and Docker says you must authenticate for pulls to be attributed to your account ([source](https://docs.docker.com/docker-hub/usage/pulls/)).
  - `registry-mirrors` in `daemon.json` mirrors Docker Hub only, not other registries ([source](https://docs.docker.com/docker-hub/image-library/mirror/)), and it can be reloaded without a restart ([source](https://docs.docker.com/reference/cli/dockerd/)).
  - A pull-through cache is a registry with `proxy.remoteurl: https://registry-1.docker.io`. If you give it upstream credentials, secure the mirror, or private content leaks through it ([source](https://docs.docker.com/docker-hub/image-library/mirror/)).
- **Likely follow-up:** The mirror keeps serving an old base image after an upstream security fix. How do you handle cache freshness?

### 17. CI runs on ephemeral runners, so every Docker build starts cold and takes 12 minutes. How do you make it fast and predictable?
- **Level:** intermediate
- **Asked in:** https://adhdecode.com/interviews/docker/buildkit-and-buildx-internals/ ("Your team builds images in CI, and build times are unpredictable." and "You've built a Docker image with BuildKit using inline cache (--cache-to type=inline)."); https://www.adaface.com/pl/blog/docker-interview-questions ("How do you ensure consistency and reproducibility of Docker builds across different environments?")
- **Key points:**
  - BuildKit can export cache to `inline`, `registry`, `local`, `gha`, `s3` or `azblob` ([source](https://docs.docker.com/build/cache/backends/)).
  - The default `docker` driver supports `inline`, `local`, `registry` and `gha` only with the containerd image store. Other backends need a different driver ([source](https://docs.docker.com/build/cache/backends/)).
  - `mode=min`, the default, caches only layers that end up in the image. `mode=max` also caches intermediate stages, and `inline` does not support the mode option ([source](https://docs.docker.com/build/cache/backends/)).
  - The pattern is `--cache-from type=registry,ref=<repo>:buildcache --cache-to type=registry,ref=<repo>:buildcache,mode=max` ([source](https://docs.docker.com/build/ci/github-actions/cache/)).
  - `RUN --mount=type=cache` persists package caches across builds on the same builder ([source](https://docs.docker.com/build/cache/optimize/)), but BuildKit does not save cache mounts in the GitHub Actions cache by default ([source](https://docs.docker.com/build/ci/github-actions/cache/)).
  - The classic builder is deprecated for Linux images, so CI should use Buildx and BuildKit ([source](https://docs.docker.com/engine/deprecated/)).
- **Likely follow-up:** Two branches write to the same cache ref. What goes wrong, and how do you key the cache?

### 18. You add AWS Graviton nodes, and pods scheduled there fail at once with `exec format error`. What happened, and how do you build images that run on both?
- **Level:** intermediate
- **Asked in:** https://adhdecode.com/interviews/docker/buildkit-and-buildx-internals/ ("You need to build Docker images for both amd64 (x86_64) and arm64 (Apple Silicon, ARM servers) architectures in CI."); https://www.secondtalent.com/interview-guide/docker/ ("How do you build one image for both amd64 and arm64?")
- **Key points:**
  - `ENOEXEC` ("exec format error") means the binary is for the wrong architecture or is not in a recognised format ([source](https://man7.org/linux/man-pages/man2/execve.2.html)).
  - An image index lists per-platform manifests with `os` and `architecture`, and the client uses the first entry that matches ([source](https://github.com/opencontainers/image-spec/blob/main/image-index.md)).
  - `docker buildx imagetools inspect <image>` shows which platforms a tag really contains ([source](https://docs.docker.com/reference/cli/docker/buildx/imagetools/inspect/)).
  - Build with `docker buildx build --platform linux/amd64,linux/arm64` ([source](https://docs.docker.com/build/building/multi-platform/)).
  - There are three strategies: QEMU emulation (simple but "much slower"), native builder nodes per architecture, or cross-compiling with `FROM --platform=$BUILDPLATFORM` and `TARGETOS`/`TARGETARCH` ([source](https://docs.docker.com/build/building/multi-platform/)).
  - Multi-platform output needs the containerd image store (the default from Engine 29.0) or the `docker-container` driver with `--push` ([source](https://docs.docker.com/build/building/multi-platform/)).
- **Likely follow-up:** The arm64 build under QEMU takes 40 minutes. What do you change?

### 19. A non-root HAProxy container must listen on port 80, and the team's fix is `--privileged`. What do you do instead?
- **Level:** intermediate
- **Asked in:** https://adhdecode.com/interviews/docker/docker-security-capabilities-and-seccomp/ ("Container runs HAProxy (non-root user `haproxy`). HAProxy needs to bind to port 80 (privileged port < 1024)."); https://linuxhandbook.com/docker-interview-questions/ (rewritten from: "How do you add the NET_BIND_SERVICE capability when running a Docker container?" and "How do you run a Docker container with all privileges enabled?"); https://github.com/bregman-arie/devops-exercises/blob/master/topics/containers/README.md ("What security best practices are there regarding containers?")
- **Key points:**
  - Linux splits root's powers into separate capabilities that can be granted one by one, and `CAP_NET_BIND_SERVICE` is the one for ports below 1024 ([source](https://man7.org/linux/man-pages/man7/capabilities.7.html)).
  - `--privileged` gives every capability, access to all host devices, and changes the AppArmor/SELinux setup, which is far more than one port needs ([source](https://docs.docker.com/engine/containers/run/)).
  - Use `--cap-drop ALL --cap-add NET_BIND_SERVICE`. Both flags take names with or without the `CAP_` prefix ([source](https://docs.docker.com/engine/containers/run/)).
  - Avoid `CAP_SYS_ADMIN`: the man page calls it "overloaded" ([source](https://man7.org/linux/man-pages/man7/capabilities.7.html)).
  - Add `--security-opt no-new-privileges` so processes cannot gain privileges through setuid binaries ([source](https://docs.docker.com/reference/cli/docker/container/run/)).
  - In Kubernetes, `securityContext.capabilities.add` takes names without `CAP_`, and `allowPrivilegeEscalation: false` sets `no_new_privs` ([source](https://kubernetes.io/docs/tasks/configure-pod-container/security-context/)).
- **Likely follow-up:** Someone needs `tcpdump` in a production container. Which capabilities would that take, and would you rather use a separate debug container?

---

## Senior

### 20. After a base-image upgrade, a service dies with "Operation not permitted" on startup. It works with `--security-opt seccomp=unconfined`, and security will not accept that. How do you fix it properly?
- **Level:** senior
- **Asked in:** https://adhdecode.com/interviews/docker/docker-security-capabilities-and-seccomp/ ("Seccomp: Docker has a default seccomp profile that blocks certain dangerous syscalls.", "Your seccomp profile blocks `chmod()` syscall (prevents file permission changes)." and "AppArmor (or SELinux on RHEL): Linux MAC (Mandatory Access Control) system.")
- **Key points:**
  - The default seccomp profile is an allowlist with a default action of `SCMP_ACT_ERRNO`. It blocks about 44 of 300+ syscalls, and a blocked call fails with a permission error ([source](https://docs.docker.com/engine/security/seccomp/)).
  - Examples of what it blocks are `keyctl`, `mount`, `unshare`, and `clone` with namespace flags. Many of these are also gated by `CAP_SYS_ADMIN` ([source](https://docs.docker.com/engine/security/seccomp/)).
  - Start from the default and allow only the extra syscall, then pass it with `--security-opt seccomp=/path/profile.json`. The CLI reads the file on the client host ([source](https://docs.docker.com/engine/security/seccomp/)).
  - Seccomp needs a kernel with `CONFIG_SECCOMP`. Check it, because a host without it silently gives no protection ([source](https://docs.docker.com/engine/security/seccomp/)).
  - Rule out AppArmor: `docker-default` is applied unless overridden, and denials appear in `dmesg` as `apparmor="DENIED"` with the profile name ([source](https://docs.docker.com/engine/security/apparmor/)).
  - In Kubernetes, use `seccompProfile.type: Localhost` for the custom profile, or `RuntimeDefault` ([source](https://kubernetes.io/docs/tasks/configure-pod-container/security-context/)).
- **Likely follow-up:** How do you find the minimal set of syscalls a new service needs without breaking it in production?

### 21. Security now requires every service to run with a read-only root filesystem, as non-root, and with no privilege escalation. Half the services crash on the first deploy. How do you roll this out?
- **Level:** senior
- **Asked in:** https://www.secondtalent.com/interview-guide/docker/ ("How do you lock down a running container further?" and "Why run containers as a non-root user?"); https://kodekloud.com/blog/docker-interview-questions/ ("Q21. Why should a container not run as root, and how do you avoid it?")
- **Key points:**
  - `--read-only` mounts the root filesystem read-only, so writes only succeed on mounted volumes ([source](https://docs.docker.com/reference/cli/docker/container/run/)).
  - Give scratch paths such as `/tmp` a `--tmpfs` mount ([source](https://docs.docker.com/reference/cli/docker/container/run/)).
  - Find who writes before you enforce: `docker ps --size` shows each container's writable-layer size, so non-zero values mark services that write to the root filesystem ([source](https://docs.docker.com/engine/storage/drivers/)).
  - Data in the writable layer is lost when the container is removed anyway, so real state belongs in volumes ([source](https://docs.docker.com/engine/storage/drivers/)).
  - `--security-opt no-new-privileges` on Docker. In Kubernetes, `allowPrivilegeEscalation` defaults to true and cannot be false for privileged or `CAP_SYS_ADMIN` containers ([source](https://docs.docker.com/reference/cli/docker/container/run/), [source](https://kubernetes.io/docs/tasks/configure-pod-container/security-context/)).
  - The Kubernetes equivalent is `readOnlyRootFilesystem: true` ([source](https://kubernetes.io/docs/tasks/configure-pod-container/security-context/)).
- **Likely follow-up:** An app writes its PID file to `/var/run` and you cannot change the code. What do you do?

### 22. Your Jenkins agents build images by mounting `/var/run/docker.sock`. Security flags it as critical. Explain the risk and design a safer CI build setup.
- **Level:** senior
- **Asked in:** https://adhdecode.com/interviews/docker/docker-in-docker-and-ci-patterns/ ("Your Jenkins CI pipeline runs in a Docker container. The pipeline needs to build Docker images" and "You're using DooD (docker socket mounting). A malicious Jenkinsfile could mount the host's root filesystem"); https://github.com/bregman-arie/devops-exercises/blob/master/topics/containers/README.md (rewritten from: "How the Docker client communicates with the daemon?")
- **Key points:**
  - The daemon runs as root, only trusted users should control it, and anyone who can talk to it can start a container with the host's `/` mounted and change it freely ([source](https://docs.docker.com/engine/security/)).
  - Docker states that the `docker` group grants root-level privileges, and the socket mount gives a CI job the same power ([source](https://docs.docker.com/engine/install/linux-postinstall/)).
  - Docker-in-Docker is not a clean fix: even `docker:<version>-dind-rootless` needs `--privileged` to lift the seccomp, AppArmor and mount masks ([source](https://docs.docker.com/engine/security/rootless/tips/)).
  - Rootless BuildKit runs `buildkitd` as non-root. In a container it needs seccomp, AppArmor and systempaths unconfined, or `--oci-worker-no-process-sandbox`, which lets builds kill processes in the daemon container ([source](https://github.com/moby/buildkit/blob/master/docs/rootless.md)).
  - If a remote daemon is used, never expose its API over HTTP without TLS. SSH (`DOCKER_HOST=ssh://...`) is an alternative ([source](https://docs.docker.com/engine/security/)).
  - Run untrusted builds on short-lived, single-tenant runners or VMs so a compromise does not reach other jobs **[unverified]**.
- **Likely follow-up:** After thousands of builds, the build host's disk is full of dangling images. How do you clean up safely?

### 23. A security mandate says no container process may run as root on the host. Plan a move to rootless Docker. What changes, and what breaks?
- **Level:** senior
- **Asked in:** https://adhdecode.com/interviews/docker/rootless-containers-and-userns/ ("Security mandate: no processes in containers can run as root (UID 0). Standard Docker daemon allows root-in-container." / "Implement rootless Docker on a host."); https://www.secondtalent.com/interview-guide/docker/ (rewritten from: "What is rootless mode?"); https://www.dataquest.io/blog/docker-interview-questions-and-answers (rewritten from: "What is rootless Docker, and when would you use it?")
- **Key points:**
  - Rootless mode runs both the daemon and containers inside a user namespace. With `userns-remap`, by contrast, the daemon still runs as root ([source](https://docs.docker.com/engine/security/rootless/)).
  - Prerequisites are `newuidmap`/`newgidmap` and at least 65,536 subordinate IDs per user in `/etc/subuid` and `/etc/subgid` ([source](https://docs.docker.com/engine/security/rootless/)).
  - UID 0 in the container has full privileges inside the namespace but none outside it, through the `uid_map` range mapping ([source](https://man7.org/linux/man-pages/man7/user_namespaces.7.html)).
  - Ports below 1024 fail unless you set `net.ipv4.ip_unprivileged_port_start` or `setcap cap_net_bind_service` on `rootlesskit` ([source](https://docs.docker.com/engine/security/rootless/tips/)).
  - `--cpus`, `--memory` and `--pids-limit` only work with cgroup v2 and systemd, and are otherwise ignored. By default only the memory and pids controllers are delegated ([source](https://docs.docker.com/engine/security/rootless/tips/)).
  - Overlay networks, AppArmor and checkpoint are not supported, `overlay2` needs kernel 5.11 or later, and `-p` does not keep client source IPs by default ([source](https://docs.docker.com/engine/security/rootless/troubleshoot/)).
- **Likely follow-up:** Why might you choose `userns-remap` instead, and what stops working with it (`--pid=host`, `--privileged`, host volume ownership)?

### 24. You need to patch `dockerd` on 300 hosts that run long-lived stateful containers, with no maintenance window. How do you do it without restarting the containers?
- **Level:** senior
- **Asked in:** https://dev.to/opssquad_ai/docker-interview-questions-master-your-next-devops-role-bfn (rewritten from: "How to Configure the Docker Daemon?"); https://github.com/bregman-arie/devops-exercises/blob/master/topics/containers/README.md (rewritten from: "What components are part of the Docker engine?")
- **Key points:**
  - By default, running containers are shut down when the daemon stops ([source](https://docs.docker.com/engine/daemon/live-restore/)).
  - Set `"live-restore": true` and apply it with `systemctl reload docker` or `SIGHUP`, with no restart needed ([source](https://docs.docker.com/engine/daemon/live-restore/), [source](https://docs.docker.com/reference/cli/dockerd/)).
  - It only covers patch releases (`YY.MM.x`), not major `YY.MM` upgrades ([source](https://docs.docker.com/engine/daemon/live-restore/)).
  - Containers are restored only if daemon options such as bridge IP and storage driver did not change ([source](https://docs.docker.com/engine/daemon/live-restore/)).
  - While the daemon is down, container output fills a 64K FIFO, and a full buffer blocks the container's logging until the daemon is back ([source](https://docs.docker.com/engine/daemon/live-restore/)).
  - It applies to standalone containers only, not Swarm services ([source](https://docs.docker.com/engine/daemon/live-restore/)).
  - Roll out the config carefully: if the same option is in both the flags and `daemon.json`, the daemon refuses to start ([source](https://docs.docker.com/reference/cli/dockerd/)).
- **Likely follow-up:** What happens to published ports and embedded DNS for those containers while `dockerd` is down?

### 25. `dockerd` crashed on a host with live-restore on. `ps` shows the containers still running, with `containerd-shim-runc-v2` as their parent, and no `runc` processes. Explain the process tree and what each part does.
- **Level:** senior
- **Asked in:** https://github.com/bregman-arie/devops-exercises/blob/master/topics/containers/README.md ("What is shim in regards to Docker?" and "True or False? Running a dozen of containers will result in having a dozen of runc processes"); https://adhdecode.com/interviews/docker/container-runtime-architecture/ ("runc (the OCI runtime) is responsible for actually starting containers."); https://kodekloud.com/blog/docker-interview-questions/ ("Q6. What actually happens when you run `docker run`?")
- **Key points:**
  - containerd does not launch containers itself. It pulls content, uses a snapshotter to lay out the rootfs, and then starts a runtime ([source](https://github.com/containerd/containerd/blob/main/docs/runtime-v2.md)).
  - The shim is what containerd invokes. It listens for ttRPC calls and fork/execs an OCI runtime such as `runc` ([source](https://github.com/containerd/containerd/blob/main/docs/runtime-v2.md)).
  - Runtime `io.containerd.runc.v2` maps to the binary `containerd-shim-runc-v2`, and one shim instance can serve several containers ([source](https://github.com/containerd/containerd/blob/main/docs/runtime-v2.md)).
  - The shim acts as a sub-reaper for exited containers and exec'd processes ([source](https://github.com/containerd/containerd/blob/main/docs/runtime-v2.md)).
  - `runc` is a low-level CLI that creates and runs a container from an OCI bundle (rootfs plus `config.json`) and is usually driven by higher-level software ([source](https://github.com/opencontainers/runc)), following the OCI `create`/`start`/`kill`/`delete` lifecycle ([source](https://github.com/opencontainers/runtime-spec/blob/main/runtime.md)).
  - Because the shim, not `dockerd` or `containerd`, is the container's parent, the containers keep running while the daemons restart **[unverified]**.
- **Likely follow-up:** What changes when the kubelet talks to containerd over CRI instead of going through `dockerd`?

### 26. A Postgres container that writes to its root filesystem on overlay2, with no volume, is slow on writes, and an app in another container fails with `EXDEV` on a directory rename. Explain both.
- **Level:** senior
- **Asked in:** https://adhdecode.com/interviews/docker/union-filesystems-and-overlay2/ ("You're debugging container I/O performance." and "Over time, the host's inode count is increasing even though you're removing containers."); https://www.adaface.com/pl/blog/docker-interview-questions ("Explain your understanding of Docker's storage drivers and how they affect container performance and storage utilization.")
- **Key points:**
  - overlay2 stacks read-only `lowerdir` layers under a writable `upperdir`, and `merged` is the container's view. All of it lives in `/var/lib/docker/overlay2` and must not be edited by hand ([source](https://docs.docker.com/engine/storage/drivers/overlayfs-driver/)).
  - The first write to an existing file copies up the whole file, even for a small change, which adds latency on large files such as database pages ([source](https://docs.docker.com/engine/storage/drivers/overlayfs-driver/)).
  - Use volumes for write-heavy workloads. They bypass the storage driver and its copy-on-write ([source](https://docs.docker.com/engine/storage/drivers/overlayfs-driver/), [source](https://docs.docker.com/engine/storage/drivers/)).
  - `rename(2)` of a directory works only if both paths are on the top layer, otherwise it returns `EXDEV`. `open(2)` read-only then read-write can give two different files ([source](https://docs.docker.com/engine/storage/drivers/overlayfs-driver/)).
  - On XFS, overlay2 needs `d_type` support (`ftype=1`, checked with `xfs_info`) ([source](https://docs.docker.com/engine/storage/drivers/overlayfs-driver/)).
  - For inode exhaustion, check `df -i` alongside `df -h`, and note that overlay2 uses fewer inodes than the legacy `overlay` driver, which was removed in Engine 24.0 ([source](https://docs.docker.com/engine/storage/drivers/overlayfs-driver/), [source](https://docs.docker.com/engine/deprecated/)). That `df -i` is the right check is **[unverified]**.
- **Likely follow-up:** How would you measure how much of a container's write traffic goes to the writable layer versus volumes?

### 27. An auditor asks you to prove that the image running in production was built by your CI from a specific commit and has not been changed since. How do you do it?
- **Level:** senior
- **Asked in:** https://www.secondtalent.com/interview-guide/docker/ ("Docker Content Trust was removed from the CLI. How do you sign images now?"); https://www.adaface.com/pl/blog/docker-interview-questions ("How do you handle versioning and rolling back Docker images in a production environment?" and "How do you ensure consistency and reproducibility of Docker builds across different environments?")
- **Key points:**
  - Deploy by digest. A digest is a hash of the content that any client can verify, so it proves the bytes have not changed ([source](https://github.com/opencontainers/image-spec/blob/main/descriptor.md), [source](https://docs.docker.com/reference/cli/docker/image/pull/)).
  - BuildKit attestations record how an image was built (provenance) and what it contains (SBOM), in in-toto format. Provenance at `mode=min` is added by default, and `--provenance=mode=max` adds more detail ([source](https://docs.docker.com/build/metadata/attestations/)).
  - Attestations are stored as separate manifests attached to the image index, so you can inspect them in the registry without pulling the image ([source](https://docs.docker.com/build/metadata/attestations/)).
  - `docker buildx imagetools inspect <image> --format "{{json .Provenance}}"` (or `.SBOM`) reads them ([source](https://docs.docker.com/reference/cli/docker/buildx/imagetools/inspect/)).
  - The default `docker` driver needs the containerd image store to produce attestations ([source](https://docs.docker.com/build/metadata/attestations/)).
  - Provenance is not a signature. Docker Content Trust and Notary v1 are retired (full shutdown 2026-12-08), and Docker points to Sigstore Cosign or Notation instead ([source](https://docs.docker.com/retired/)).
- **Likely follow-up:** How would you enforce at deploy time that only signed images from your registry can run?

### 28. A distroless Go service in production gets intermittent connection resets to a downstream. The image has no shell, `curl` or `tcpdump`. How do you debug it without rebuilding the image?
- **Level:** senior
- **Asked in:** https://adhdecode.com/interviews/docker/docker-networking-modes-internals/ ("Container with custom network mode --network container:another-container."); https://kodekloud.com/blog/docker-interview-questions/ (rewritten from: "Q24. What is a distroless or minimal base image, and why use one?"); https://www.adaface.com/pl/blog/docker-interview-questions ("How would you go about debugging a Docker container that is experiencing issues in a production environment?")
- **Key points:**
  - Get the host PID from `docker inspect` (`State.Pid`) ([source](https://github.com/moby/moby/blob/master/api/swagger.yaml)), then `nsenter -t <pid> -n` runs host tools such as `tcpdump` or `ss` inside the container's network namespace ([source](https://man7.org/linux/man-pages/man1/nsenter.1.html)).
  - Or start a tools container that joins the target's namespaces: `--network container:<name>` ([source](https://docs.docker.com/engine/network/)) and `--pid container:<name>` ([source](https://docs.docker.com/reference/cli/docker/container/run/)).
  - In `container:` network mode, flags such as `--dns`, `--publish` and `--hostname` are not supported, because the network stack belongs to the target ([source](https://docs.docker.com/engine/network/)).
  - `docker debug` opens a shell with a toolbox in slim images without changing them. On a running container, file changes are visible to the container ([source](https://docs.docker.com/reference/cli/docker/debug/)).
  - In Kubernetes, use ephemeral containers (`kubectl debug`) with process namespace sharing. They need `patch` on `pods/ephemeralcontainers`, which the default `admin` and `edit` roles do not include ([source](https://kubernetes.io/docs/concepts/workloads/pods/ephemeral-containers/)).
- **Likely follow-up:** The debug container needs `NET_RAW` to capture packets. How do you keep that from becoming a standing privilege?

### 29. You inherit 15 services running with `docker compose` on one VM, and leadership wants them on Kubernetes within a quarter. How do you plan the migration?
- **Level:** senior
- **Asked in:** https://www.adaface.com/pl/blog/docker-interview-questions (rewritten from: "Explain your experience with Docker Swarm or Kubernetes for orchestrating Docker containers. What are the pros and cons of each, and when would you choose one over the other?" and "Explain your experience with using Docker in different environments, such as development, testing, and production."); https://www.dataquest.io/blog/docker-interview-questions-and-answers (rewritten from: "What is Docker Swarm, and how does it compare to Kubernetes?")
- **Key points:**
  - `kompose convert` produces a first draft of Deployments, Services and PersistentVolumeClaims, and warns about keys it ignores, such as `networks` and `build` ([source](https://kubernetes.io/docs/tasks/configure-pod-container/translate-compose-kubernetes/)).
  - Restart policies map as follows: `always` or unset becomes a controller with `Always`, `on-failure` a Pod with `OnFailure`, and `no` a Pod with `Never` ([source](https://kubernetes.io/docs/tasks/configure-pod-container/translate-compose-kubernetes/)).
  - A service with a volume gets the `Recreate` strategy, so it has downtime on every deploy until storage is redesigned ([source](https://kubernetes.io/docs/tasks/configure-pod-container/translate-compose-kubernetes/)).
  - Turn `HEALTHCHECK` into probes: liveness restarts, readiness gates traffic, startup protects slow boots ([source](https://kubernetes.io/docs/concepts/configuration/liveness-readiness-startup-probes/)).
  - Kubernetes has no direct equivalent of Compose `depends_on`, so services must retry their dependencies and rely on readiness **[unverified]**.
  - Requests drive scheduling, CPU limits throttle and memory limits OOM-kill, so size them from measured usage ([source](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/)).
  - Kubernetes Secrets are stored unencrypted in etcd by default, so turn on encryption at rest and least-privilege RBAC ([source](https://kubernetes.io/docs/concepts/configuration/secret/)).
- **Likely follow-up:** Postgres runs in Compose with a named volume. Does it move into the cluster, or to a managed database? Why?

### 30. Your fleet is moving from an OS image with cgroup v1 to one with cgroup v2. What can break, and what do you check before the rollout?
- **Level:** senior
- **Asked in:** https://www.secondtalent.com/interview-guide/docker/ ("What does the cgroup v1 deprecation mean for teams?"); https://www.adaface.com/pl/blog/docker-interview-questions (rewritten from: "Explain your understanding of Docker's underlying architecture and how it utilizes Linux kernel features like namespaces and cgroups.")
- **Key points:**
  - Docker deprecated cgroup v1 in v29.0, with support continuing until May 2029 ([source](https://docs.docker.com/engine/deprecated/)). Kubernetes deprecated it in v1.35, and the kubelet refuses to start on v1 by default unless `failCgroupV1: false` ([source](https://kubernetes.io/docs/concepts/architecture/cgroups/)).
  - Check the version with `stat -fc %T /sys/fs/cgroup/` (`cgroup2fs` means v2) or by looking for `/sys/fs/cgroup/cgroup.controllers` ([source](https://kubernetes.io/docs/concepts/architecture/cgroups/), [source](https://docs.docker.com/engine/containers/runmetrics/)).
  - Paths change, for example to `/sys/fs/cgroup/system.slice/docker-<id>.scope/` with the systemd driver, so home-grown monitoring scripts that read v1 paths break ([source](https://docs.docker.com/engine/containers/runmetrics/)).
  - File names and semantics change: `memory.max`, `memory.high`, `cpu.max`, and `cpu.weight` (default 100) instead of v1 shares ([source](https://docs.kernel.org/admin-guide/cgroup-v2.html)).
  - Upgrade runtimes and agents first: JDK 8u372, 11.0.16 or 15 and later, `automaxprocs` 1.5.1 or later, cAdvisor 0.43.0 or later ([source](https://kubernetes.io/docs/concepts/architecture/cgroups/)).
  - Kubernetes on v2 needs kernel 5.8 or later, containerd 1.4 or later, and the systemd cgroup driver for both kubelet and runtime ([source](https://kubernetes.io/docs/concepts/architecture/cgroups/)).
- **Likely follow-up:** Rootless Docker users say `--memory` is ignored on the old hosts. Why, and does the move to v2 fix it?

---

## Sources

### Question sources (what interviewers ask)
- KodeKloud, "Docker interview questions": https://kodekloud.com/blog/docker-interview-questions/
- KodeKloud Notes, scenario-based prep, Docker section: https://notes.kodekloud.com/_llms/courses/dev-ops-interview-questions-and-answers-scenario-based-prep.txt
- KodeKloud Notes, "Container Died with Exit Code 137": https://notes.kodekloud.com/docs/DevOps-Interview-Questions-and-Answers-Scenario-Based-Prep/Docker/Container-Died-with-Exit-Code-137/page.md
- KodeKloud Notes, "Why docker rm Doesn't Free All Disk Space": https://notes.kodekloud.com/docs/DevOps-Interview-Questions-and-Answers-Scenario-Based-Prep/Docker/Why-docker-rm-Doesnt-Free-All-Disk-Space/page.md
- Second Talent, Docker interview guide: https://www.secondtalent.com/interview-guide/docker/
- Dataquest, Docker interview questions and answers: https://www.dataquest.io/blog/docker-interview-questions-and-answers
- Linux Handbook, Docker interview questions: https://linuxhandbook.com/docker-interview-questions/
- Adaface, Docker interview questions: https://www.adaface.com/pl/blog/docker-interview-questions
- DEV Community (opssquad_ai), Docker interview questions: https://dev.to/opssquad_ai/docker-interview-questions-master-your-next-devops-role-bfn
- GitHub, bregman-arie/devops-exercises, containers topic: https://github.com/bregman-arie/devops-exercises/blob/master/topics/containers/README.md
- adhdecode, Container Logging Drivers: https://adhdecode.com/interviews/docker/container-logging-drivers/
- adhdecode, Container Resource Limits and OOM Kills: https://adhdecode.com/interviews/docker/container-resource-limits-and-oom/
- adhdecode, Container Runtime Architecture: https://adhdecode.com/interviews/docker/container-runtime-architecture/
- adhdecode, Docker Networking Modes and Internals: https://adhdecode.com/interviews/docker/docker-networking-modes-internals/
- adhdecode, Docker Health Checks in Production: https://adhdecode.com/interviews/docker/docker-health-checks-in-production/
- adhdecode, Docker-in-Docker and CI Build Patterns: https://adhdecode.com/interviews/docker/docker-in-docker-and-ci-patterns/
- adhdecode, Docker Security: Capabilities and Seccomp: https://adhdecode.com/interviews/docker/docker-security-capabilities-and-seccomp/
- adhdecode, Registry Mirroring and Pull-Through Cache: https://adhdecode.com/interviews/docker/registry-mirroring-and-pull-through-cache/
- adhdecode, Union Filesystems and OverlayFS: https://adhdecode.com/interviews/docker/union-filesystems-and-overlay2/
- adhdecode, BuildKit and Buildx Internals: https://adhdecode.com/interviews/docker/buildkit-and-buildx-internals/
- adhdecode, Rootless Containers and User Namespaces: https://adhdecode.com/interviews/docker/rootless-containers-and-userns/

### Primary sources (what a correct answer says)
Docker documentation:
- Running containers (exit status, capabilities): https://docs.docker.com/engine/containers/run/
- `docker container run` reference: https://docs.docker.com/reference/cli/docker/container/run/
- Start containers automatically (restart policies): https://docs.docker.com/engine/containers/start-containers-automatically/
- Run multiple processes in a container: https://docs.docker.com/engine/containers/multi-service_container/
- Resource constraints: https://docs.docker.com/engine/containers/resource_constraints/
- Runtime metrics: https://docs.docker.com/engine/containers/runmetrics/
- Configure logging drivers: https://docs.docker.com/engine/logging/configure/
- JSON File logging driver: https://docs.docker.com/engine/logging/drivers/json-file/
- Local logging driver: https://docs.docker.com/engine/logging/drivers/local/
- Dual logging: https://docs.docker.com/engine/logging/dual-logging/
- Prune unused objects: https://docs.docker.com/engine/manage-resources/pruning/
- `docker system df`: https://docs.docker.com/reference/cli/docker/system/df/
- `docker container rm`: https://docs.docker.com/reference/cli/docker/container/rm/
- `docker system events`: https://docs.docker.com/reference/cli/docker/system/events/
- `docker inspect`: https://docs.docker.com/reference/cli/docker/inspect/
- `docker container logs`: https://docs.docker.com/reference/cli/docker/container/logs/
- `docker container exec`: https://docs.docker.com/reference/cli/docker/container/exec/
- `docker container stats`: https://docs.docker.com/reference/cli/docker/container/stats/
- `docker debug`: https://docs.docker.com/reference/cli/docker/debug/
- `docker image pull`: https://docs.docker.com/reference/cli/docker/image/pull/
- `docker buildx imagetools inspect`: https://docs.docker.com/reference/cli/docker/buildx/imagetools/inspect/
- `dockerd` reference: https://docs.docker.com/reference/cli/dockerd/
- Dockerfile reference (HEALTHCHECK): https://docs.docker.com/reference/dockerfile/
- Compose startup order: https://docs.docker.com/compose/how-tos/startup-order/
- Networking overview (DNS, container network mode): https://docs.docker.com/engine/network/
- Bridge network driver: https://docs.docker.com/engine/network/drivers/bridge/
- Host network driver: https://docs.docker.com/engine/network/drivers/host/
- Port publishing: https://docs.docker.com/engine/network/port-publishing/
- Packet filtering and firewalls: https://docs.docker.com/engine/network/packet-filtering-firewalls/
- Docker with iptables (DOCKER-USER): https://docs.docker.com/engine/network/firewall-iptables/
- Docker Hub usage and limits: https://docs.docker.com/docker-hub/usage/
- Docker Hub pull usage: https://docs.docker.com/docker-hub/usage/pulls/
- Docker Hub mirror: https://docs.docker.com/docker-hub/image-library/mirror/
- Cache storage backends: https://docs.docker.com/build/cache/backends/
- Optimize cache usage (cache mounts): https://docs.docker.com/build/cache/optimize/
- GitHub Actions cache: https://docs.docker.com/build/ci/github-actions/cache/
- Multi-platform builds: https://docs.docker.com/build/building/multi-platform/
- Build attestations: https://docs.docker.com/build/metadata/attestations/
- Deprecated Engine features: https://docs.docker.com/engine/deprecated/
- Retired features (Docker Content Trust): https://docs.docker.com/retired/
- Docker Engine security: https://docs.docker.com/engine/security/
- Linux post-install (docker group): https://docs.docker.com/engine/install/linux-postinstall/
- Seccomp profiles: https://docs.docker.com/engine/security/seccomp/
- AppArmor profiles: https://docs.docker.com/engine/security/apparmor/
- Rootless mode: https://docs.docker.com/engine/security/rootless/
- Rootless tips: https://docs.docker.com/engine/security/rootless/tips/
- Rootless troubleshooting: https://docs.docker.com/engine/security/rootless/troubleshoot/
- User namespace remap: https://docs.docker.com/engine/security/userns-remap/
- Live restore: https://docs.docker.com/engine/daemon/live-restore/
- Storage drivers: https://docs.docker.com/engine/storage/drivers/
- OverlayFS storage driver: https://docs.docker.com/engine/storage/drivers/overlayfs-driver/

moby, BuildKit, containerd and runc source and docs:
- Engine API definitions (container state, health): https://github.com/moby/moby/blob/master/api/swagger.yaml
- Health check logic: https://github.com/moby/moby/blob/master/daemon/health.go
- Restart manager (backoff): https://github.com/moby/moby/blob/master/daemon/internal/restartmanager/restartmanager.go
- resolv.conf handling: https://github.com/moby/moby/blob/master/daemon/libnetwork/internal/resolvconf/resolvconf.go
- resolv.conf path and systemd-resolved detection: https://github.com/moby/moby/blob/master/daemon/libnetwork/internal/resolvconf/resolvconf_path.go
- Rootless BuildKit: https://github.com/moby/buildkit/blob/master/docs/rootless.md
- containerd runtime v2 and shims: https://github.com/containerd/containerd/blob/main/docs/runtime-v2.md
- runc: https://github.com/opencontainers/runc

OCI specifications:
- Runtime spec, lifecycle: https://github.com/opencontainers/runtime-spec/blob/main/runtime.md
- Image spec, descriptor and digest: https://github.com/opencontainers/image-spec/blob/main/descriptor.md
- Image spec, image index: https://github.com/opencontainers/image-spec/blob/main/image-index.md

Kernel and man pages:
- cgroup v2: https://docs.kernel.org/admin-guide/cgroup-v2.html
- capabilities(7): https://man7.org/linux/man-pages/man7/capabilities.7.html
- user_namespaces(7): https://man7.org/linux/man-pages/man7/user_namespaces.7.html
- nsenter(1): https://man7.org/linux/man-pages/man1/nsenter.1.html
- execve(2): https://man7.org/linux/man-pages/man2/execve.2.html
- ss(8): https://man7.org/linux/man-pages/man8/ss.8.html

Kubernetes documentation:
- About cgroup v2: https://kubernetes.io/docs/concepts/architecture/cgroups/
- Resource management for Pods and containers: https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/
- Liveness, readiness and startup probes: https://kubernetes.io/docs/concepts/configuration/liveness-readiness-startup-probes/
- Ephemeral containers: https://kubernetes.io/docs/concepts/workloads/pods/ephemeral-containers/
- Security context: https://kubernetes.io/docs/tasks/configure-pod-container/security-context/
- Secrets: https://kubernetes.io/docs/concepts/configuration/secret/
- Translate a Docker Compose file (Kompose): https://kubernetes.io/docs/tasks/configure-pod-container/translate-compose-kubernetes/
