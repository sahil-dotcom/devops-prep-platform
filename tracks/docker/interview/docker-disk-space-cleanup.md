---
id: docker-disk-space-cleanup
track: docker
level: beginner
title: "`/var/lib/docker` uses 100 GB but `docker ps -a` is empty. Where did the space go?"
---
Your CI build server reports 100 GB used under `/var/lib/docker`, but `docker ps -a` is empty. Where did the space go, and how do you get it back safely?

## Key points
- `docker system df` shows space used by images, containers, local volumes and build cache, with a RECLAIMABLE column; `-v` lists each object.
- `docker rm` without `-v` leaves a container's anonymous volumes behind, and named volumes are never removed by `rm`.
- `docker image prune` removes only dangling images; `-a` removes every image no container uses.
- `docker system prune` does not touch volumes unless you add `--volumes`, which removes unused anonymous volumes only.
- Build cache is separate and often the biggest item on a CI host: `docker buildx prune`, with a filter such as `until=24h`.
- `/var/lib/docker` is only the default `data-root`, so it can live on its own disk to protect the root filesystem.

## Model answer
An empty `docker ps -a` only means there are no containers. The space is in the other things Docker keeps. I start with `docker system df`, which splits usage into images, containers, local volumes and build cache, with how much of each is reclaimable. `docker system df -v` lists them one by one.

On a CI host there are usually three culprits. First, images: every build leaves layers, and old tags or dangling images (untagged leftovers of rebuilt tags) pile up. `docker image prune` removes the dangling ones, and `docker image prune -a --filter until=168h` removes any image not used by a container that is older than a week. Second, build cache, which BuildKit keeps separately and which is not removed by image pruning: `docker buildx prune --filter until=24h`, or with a size limit kept by the builder's GC settings. Third, volumes: containers removed with `docker rm` but without `-v` leave their anonymous volumes behind, for example from images with a `VOLUME` instruction. `docker volume ls -f dangling=true` shows them.

The safe order is to look first, then prune by type with filters, and to be careful with volumes because that is where data lives. `docker system prune` removes stopped containers, unused networks, dangling images and build cache, but leaves volumes alone unless you add `--volumes`, and even then only anonymous ones. Named volumes need `docker volume prune --all`, which I would only run on a host I know holds no data.

To stop it recurring, schedule a prune with filters, set BuildKit garbage collection limits, and move `data-root` to a separate disk so a full Docker disk cannot take the whole host down.

## Follow-ups
### Which of these commands would you never run on a host that runs a database container, and why?
`docker volume prune --all` and `docker system prune --volumes` while the database is stopped. A stopped container's volume counts as unused, so you would delete the database's data.

### Why does deleting files under `/var/lib/docker/overlay2` by hand make things worse?
Docker tracks every layer in its own metadata. Removing directories behind its back leaves images and containers pointing at layers that no longer exist, and they fail in odd ways. Always go through the CLI.

## Sources
- Asked in: https://notes.kodekloud.com/docs/DevOps-Interview-Questions-and-Answers-Scenario-Based-Prep/Docker/Why-docker-rm-Doesnt-Free-All-Disk-Space/page.md ; https://www.secondtalent.com/interview-guide/docker/ ; https://www.dataquest.io/blog/docker-interview-questions-and-answers
- https://docs.docker.com/reference/cli/docker/system/df/
- https://docs.docker.com/reference/cli/docker/container/rm/
- https://docs.docker.com/engine/manage-resources/pruning/
- https://docs.docker.com/reference/cli/dockerd/
