---
id: docker-volumes-and-networks
track: docker
level: beginner
title: Why a named volume and a user-defined network?
fromLab: docker-app-and-db
---
In the Lab you ran the app and Postgres with plain `docker run`, using a named volume for the data and a user-defined network. Why those, rather than a bind mount and the default bridge network?

## Key points
- A container's writable layer is deleted with the container, so the database's data must live in a volume.
- A named volume is managed by Docker, independent of the host's paths, and survives removing the container.
- A bind mount ties the container to a host path and to the host's file ownership and permissions.
- Bind mounts suit development (mounting source code); named volumes suit data the container owns.
- A user-defined network gives built-in DNS, so containers reach each other by name (`db`).
- The default bridge has no name resolution, only IP addresses, which change when a container is recreated.
- A user-defined network also isolates the containers from ones on other networks.

## Model answer
A container's filesystem is the image plus a thin writable layer, and that layer is gone when the container is removed. Postgres keeps its data in `/var/lib/postgresql/data`, so that path has to be a volume or the data dies with the container.

I used a named volume (`-v pgdata:/var/lib/postgresql/data`) because Docker manages it: it is not tied to any host path, Docker initialises it with the image's contents and ownership, and it outlives the container, so I can remove and recreate the database container and keep the data. A bind mount maps a host directory in. That is ideal for development, when I want to edit source on the host, but for a database it ties me to that host's layout, and the host's file ownership and permissions often clash with the uid Postgres runs as.

For networking, I created a network with `docker network create` and attached both containers. User-defined networks have Docker's embedded DNS, so the app connects to `db` by name in `DATABASE_URL`. The default bridge only offers IP addresses; those change when a container is recreated, and the old `--link` workaround is legacy. A user-defined network also keeps these containers apart from everything on other networks.

## Follow-ups
### Where does a named volume actually live?
Under Docker's data directory on the host, typically `/var/lib/docker/volumes/<name>/_data`, managed through `docker volume` commands rather than by path.

### How do you back up a named volume?
Run a throwaway container that mounts the volume and a host directory, and archive one into the other, for example `docker run --rm -v pgdata:/data -v "$PWD":/backup alpine tar czf /backup/pgdata.tgz -C /data .`. For a live database, prefer its own dump tool, such as `pg_dump`.

### What does `docker volume prune` remove?
Volumes not used by any container. Since Docker 23 it removes only anonymous volumes unless you pass `--all`, which removes unused named volumes too. Treat it as a way to lose data.

### When would you use `--network host`?
When you need the host's network stack directly, for performance or to bind many ports. You lose port isolation and name resolution between containers, and on Docker Desktop it does not behave the same as on Linux.
