`depends_on: [db]` only sets the start order: Compose starts `app` as soon as the `db` container is running. Postgres needs a moment after that before it accepts connections, so the app's first connection fails, it exits, and `restart: on-failure` hides the crash behind a restart. `docker compose ps` shows the app up, and only `RestartCount` gives it away.

Give `db` a healthcheck and make `app` wait for it:

```yaml
  db:
    healthcheck:
      test: ["CMD", "pg_isready", "-h", "localhost", "-U", "postgres"]
      interval: 2s
      timeout: 3s
      retries: 15
  app:
    depends_on:
      db:
        condition: service_healthy
```

`docker compose up` now holds `app` back until the healthcheck passes. Use `-h localhost`: on the first start with an empty volume, `postgres:16` initialises the database on a temporary server that listens only on its Unix socket, so a bare `pg_isready` can pass a moment before Postgres accepts TCP connections. Keep the restart policy for real failures. It just should not fire on a normal start.

A healthcheck only orders startup. If Postgres restarts later, the app still has to retry its connections itself.
