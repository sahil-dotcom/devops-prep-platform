---
id: docker-compose-limits
track: docker
level: intermediate
title: When does Compose stop being enough, and what pushes you to Kubernetes?
---
Your team runs everything with Docker Compose. When does Compose stop being enough, and what pushes you to an orchestrator such as Kubernetes?

## Key points
- Compose runs containers on one host, so the host is a single point of failure and the limit on capacity.
- There is no scheduler: nothing places containers across machines or moves them when a machine dies.
- Restart policies restart a container on the same host; nothing reschedules it elsewhere.
- No built-in rolling updates with health gates and rollback, so deploys mean downtime or scripting.
- No autoscaling, and `--scale` gives replicas on one host with no load balancing beyond Docker's DNS.
- Secrets, config and service discovery across hosts, plus RBAC, quotas and network policies, need an orchestrator.
- Compose remains a good fit for local development, CI and small single-host deployments.

## Model answer
Compose is a way to describe and run a set of containers on one Docker host. That is its strength and its limit. It is excellent for local development, CI environments and a small service on one VM where some downtime is acceptable.

It stops being enough when you need more than one machine. With one host, that host is the single point of failure and the ceiling on capacity. Compose has no scheduler, so nothing decides where containers should run, and if the host dies nothing brings them up elsewhere; a `restart:` policy only restarts a container on the same host. Deploys are `docker compose up` replacing containers, with no rolling update that waits for health checks and rolls back on failure. Scaling is manual and stays on one host, with no autoscaling on CPU or queue depth.

An orchestrator such as Kubernetes adds those: a scheduler across a cluster, a desired state it continually reconciles (rescheduling pods off failed nodes), Deployments with rolling updates, readiness gates and rollback, Services and Ingress for stable discovery and load balancing, horizontal autoscaling, Secrets and ConfigMaps, and multi-tenant controls such as RBAC, resource quotas and network policies. The price is real operational complexity, so the trigger is a concrete need: high availability, more than one host's worth of load, frequent zero-downtime deploys, or many teams sharing a platform. Managed options such as ECS, Cloud Run or a managed Kubernetes service cut that cost.

## Follow-ups
### Your app crashes on startup because Postgres is not ready yet, even with `depends_on`. Why?
Plain `depends_on` only waits for the database container to start, not for Postgres to accept connections. Give Postgres a `healthcheck` (for example `pg_isready`) and use `depends_on: db: condition: service_healthy`.

### Does `service_healthy` solve the startup race for good?
Only at startup on one host. The database can restart or fail over later, and Kubernetes has no startup ordering at all. The app should retry its connection with backoff; ordering is a convenience, not a guarantee.

### How does Kubernetes handle the same problem?
There is no `depends_on`. The app retries; a readiness probe keeps it out of the Service until it can reach its dependencies; an init container can wait for them before the main container starts.

### What about Docker Swarm?
Swarm runs Compose files across a cluster, with scheduling, rolling updates and secrets, and is far simpler than Kubernetes. Its ecosystem and adoption are much smaller, so most teams that outgrow Compose go to Kubernetes or a managed container service.
