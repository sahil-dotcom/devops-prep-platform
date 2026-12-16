---
id: docker-compose-to-kubernetes
track: docker
level: senior
title: "15 services run on `docker compose` on one VM, and they must move to Kubernetes this quarter. Plan it."
---
You inherit 15 services running with `docker compose` on one VM, and leadership wants them on Kubernetes within a quarter. How do you plan the migration?

## Key points
- `kompose convert` produces a first draft of Deployments, Services and PersistentVolumeClaims, and warns about keys it ignores.
- Compose restart policies map: `always` or unset becomes a Deployment, `on-failure` a Pod with `OnFailure`, `no` a Pod with `Never`.
- A service with a volume gets the `Recreate` strategy, so it has downtime on every deploy until storage is redesigned.
- `HEALTHCHECK`s become probes: liveness restarts, readiness gates traffic, startup protects slow boots.
- Kubernetes has no startup ordering like `depends_on`, so services must retry their dependencies and rely on readiness.
- Set requests and limits from measured usage, and move secrets into Kubernetes Secrets with encryption at rest and tight RBAC.

## Model answer
I would treat it as a series of small migrations, not one big conversion, and spend the first weeks on inventory.

For each of the 15 services I record: is it stateless or does it hold data; what it talks to; which ports are public; its health checks; its real CPU and memory use from `docker stats` or monitoring; and its configuration and secrets. That sorts them into easy stateless services, stateful ones, and anything odd, such as services using host networking or the Docker socket.

`kompose convert` on the Compose file gives a useful first draft of Deployments, Services and PersistentVolumeClaims, but I would treat it as a starting point. It ignores keys such as `networks` and `build`, maps restart policies to different controller types, and gives any service with a volume the `Recreate` strategy, which means downtime on every deploy until its storage is redesigned. The output then goes into Helm charts or Kustomize, in Git, deployed by CI or GitOps.

Several things need real redesign. Compose `depends_on` has no equivalent: Pods start in any order, so services must retry connections, and readiness probes keep them out of traffic until they are ready. Health checks become liveness, readiness and startup probes with different jobs. Requests drive scheduling and limits throttle CPU and OOM-kill memory, so I size them from the measured numbers. Secrets move from `.env` files into Kubernetes Secrets, or an external secrets operator, with encryption at rest turned on and RBAC limiting who can read them, because by default they are only base64 in etcd.

Then migrate in waves, stateless services first, running in the cluster alongside Compose, and switch traffic gradually at the load balancer, with rollback by switching back. Stateful services go last, after deciding whether they move into the cluster or to managed services.

## Follow-ups
### Postgres runs in Compose with a named volume. Does it move into the cluster, or to a managed database? Why?
Usually to a managed database such as RDS: backups, failover, upgrades and storage are handled, and running databases on Kubernetes needs operators and storage expertise the team may not have. In-cluster is reasonable with a mature operator and a team that can run it.

### How do you cut over with minimal downtime?
Run both side by side, point the load balancer or DNS at both with weights, and shift traffic gradually while watching error rates. Keep the Compose stack ready until the new path has run through a normal peak.

## Sources
- Asked in: https://www.adaface.com/pl/blog/docker-interview-questions ; https://www.dataquest.io/blog/docker-interview-questions-and-answers
- https://kubernetes.io/docs/tasks/configure-pod-container/translate-compose-kubernetes/
- https://kubernetes.io/docs/concepts/configuration/liveness-readiness-startup-probes/
- https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/
- https://kubernetes.io/docs/concepts/configuration/secret/
- Unverified: that Kubernetes has no direct equivalent of Compose `depends_on` was not traced to a primary source.
