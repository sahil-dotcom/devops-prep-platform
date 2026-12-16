---
id: docker-hub-rate-limits
track: docker
level: intermediate
title: "40% of CI jobs fail on `docker pull` with HTTP 429. What happened, and what do you put in place?"
---
On Monday morning, 40% of CI jobs fail on `docker pull` with HTTP 429. Nothing changed in the pipelines. What happened, and what do you put in place?

## Key points
- 429 with "You have reached your pull rate limit" is Docker Hub's pull rate limit.
- Unauthenticated pulls are limited per IPv4 address (or IPv6 /64) per 6 hours, so runners behind one NAT IP share one budget.
- Authenticated pulls count against the account's own, higher limit, so CI should log in with a service account.
- A manifest GET counts as a pull and HEAD does not; the `ratelimit-limit` and `ratelimit-remaining` headers show the budget.
- `registry-mirrors` in `daemon.json` points the daemon at a mirror, but it mirrors Docker Hub only.
- A pull-through cache is a registry with `proxy.remoteurl` set to Docker Hub; if it holds upstream credentials, secure it, or private content leaks.

## Model answer
HTTP 429 with "You have reached your pull rate limit" is Docker Hub telling us we used up our pull budget. Anonymous pulls are counted per source IP address, 100 per 6 hours for an IPv4 address or IPv6 /64, and all our runners leave through one NAT gateway, so they share one budget. Monday morning is the busiest time, many jobs pull at once, and once the budget is spent, everyone fails until the window moves on. Nothing in our pipelines changed; our volume or Docker Hub's limits did.

To confirm, I check the headers: a request for a manifest returns `ratelimit-limit` and `ratelimit-remaining`. A `HEAD` request does not count as a pull, so it is a safe way to check.

The fixes, quickest first. Authenticate: CI runs `docker login` with a service account or organisation token, so pulls count against that account's higher limit, not the shared IP. Then stop pulling from Docker Hub on every job. A pull-through cache is a registry configured with `proxy.remoteurl: https://registry-1.docker.io`; the first pull fetches from Docker Hub, and later ones are served locally. Managed options exist, such as ECR pull-through cache rules or Artifactory. The daemon is pointed at it with `registry-mirrors` in `daemon.json`, which can be reloaded without a restart, though that setting only applies to Docker Hub images. Finally, copy the base images we depend on into our own registry and build from those, which also removes Docker Hub from our critical path entirely.

If the cache holds upstream credentials, it must itself require authentication, or anyone who can reach it can pull what those credentials can see.

## Follow-ups
### The mirror keeps serving an old base image after an upstream security fix. How do you handle cache freshness?
Mutable tags are cached until the cache's TTL expires or the entry is refreshed. Pull base images by digest and update the digest on purpose, set a sensible TTL on the cache, and rebuild images regularly so fixes flow through.

### How can you check the remaining budget without using it up?
Send a `HEAD` request for a manifest with the same credentials CI uses. `HEAD` requests do not count as pulls, and the response carries the `ratelimit-limit` and `ratelimit-remaining` headers.

## Sources
- Asked in: https://adhdecode.com/interviews/docker/registry-mirroring-and-pull-through-cache/ ; https://github.com/bregman-arie/devops-exercises/blob/master/topics/containers/README.md
- https://docs.docker.com/docker-hub/usage/
- https://docs.docker.com/docker-hub/usage/pulls/
- https://docs.docker.com/docker-hub/image-library/mirror/
- https://docs.docker.com/reference/cli/dockerd/
