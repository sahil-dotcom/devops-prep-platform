---
id: docker-healthchecks
track: docker
level: intermediate
title: "An unhealthy container was never restarted, and Compose started the app before its database. Why?"
---
A container has shown `(unhealthy)` for an hour and Docker never restarted it. On another stack, Compose started the app before the database was ready, and the app crashed. Explain both and fix them.

## Key points
- `HEALTHCHECK` defaults: interval 30s, timeout 30s, start period 0s, retries 3; exit 0 is healthy and 1 is unhealthy.
- A container becomes `unhealthy` only after `retries` failures in a row, and failures during the start period do not count.
- Plain Docker only records the health status and emits a `health_status` event; restart policies act on the process exiting, not on health.
- The last probe results, with the first 4096 bytes of output, are visible in `docker inspect` under `State.Health`.
- By default Compose `depends_on` waits only until the dependency's container is running, not until it is ready.
- `depends_on` with `condition: service_healthy` waits for the dependency's health check to pass.

## Model answer
Both come from the same gap: "running" is not the same as "healthy", and Docker on its own mostly does not act on health.

For the first, a `HEALTHCHECK` makes the daemon run a probe command at an interval and record the result. After `retries` failures in a row, three by default, the status becomes `unhealthy`, and Docker emits a `health_status: unhealthy` event. That is all. Restart policies react to the main process exiting, and an unhealthy process is still running, so nothing restarts it. Swarm and other orchestrators replace unhealthy tasks, but a standalone container just stays unhealthy. To see why it failed, `docker inspect --format '{{json .State.Health}}' <name>` shows the last probe runs with their exit codes and output. The fix depends on the intent: if the app can hang without exiting, either have something act on the event, such as an autoheal sidecar or the orchestrator, or better, make the app exit when it is broken so the restart policy can do its job.

For the second, Compose `depends_on` by default only orders startup: it waits until the database container is started, not until Postgres accepts connections, which can take seconds or, with migrations, much longer. The fix is to give the database a health check, such as `pg_isready`, and in the app use `depends_on: db: condition: service_healthy`. A `start_period` gives slow starters time before failures count.

Even so, the app should retry its connection with backoff. The database can restart later, and in Kubernetes there is no startup ordering at all, so code that survives a dependency being briefly unavailable is the real fix. Health checks are the safety net.

## Follow-ups
### Your health check queries the database. What happens when 200 replicas roll out at once?
Every probe adds load to the database, and if the database slows down, every app is marked unhealthy at once and may be restarted together, which makes the outage worse. A liveness check should test the process itself; dependency checks belong in readiness.

### How do Kubernetes probes differ from a Docker `HEALTHCHECK`?
Kubernetes splits it into three: a failing liveness probe restarts the container, a failing readiness probe removes the Pod from Service endpoints, and a startup probe holds both off until the app has started. Kubernetes ignores the image's `HEALTHCHECK`.

## Sources
- Asked in: https://adhdecode.com/interviews/docker/docker-health-checks-in-production/ ; https://www.dataquest.io/blog/docker-interview-questions-and-answers ; https://www.secondtalent.com/interview-guide/docker/
- https://docs.docker.com/reference/dockerfile/
- https://github.com/moby/moby/blob/master/daemon/health.go
- https://github.com/moby/moby/blob/master/daemon/internal/restartmanager/restartmanager.go
- https://docs.docker.com/compose/how-tos/startup-order/
- https://kubernetes.io/docs/concepts/configuration/liveness-readiness-startup-probes/
