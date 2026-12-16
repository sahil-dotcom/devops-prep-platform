# Fix the Compose startup race

`/lab/compose.yaml` runs the Example App (in `/lab/app`) with Postgres. When the app starts, it creates its table and then serves on port 8000. If Postgres does not answer, it exits.

The stack is already up, and the app answers on `localhost:8000`, but only after it crashed and restarted on the way. Every cold start is a race between the app and Postgres, and the app loses.

Change `compose.yaml` so that:

- Postgres has a **healthcheck**, and it passes
- the app **waits for Postgres to be healthy** before it starts
- after `docker compose down -v` and `docker compose up -d`, a cold start from an empty volume, the app is up with **no restarts**

Useful commands: `docker compose ps`, `docker compose logs app`, `docker inspect -f '{{.RestartCount}}' lab-app-1`, `wget -qO- localhost:8000/items`.

Then press **Check**. The check runs `docker compose down -v` and `docker compose up -d` itself, so the items you added are gone afterwards.
