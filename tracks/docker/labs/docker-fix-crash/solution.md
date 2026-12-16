Two problems, one behind the other.

1. **The app exits at startup.** `docker logs app` ends with `DATABASE_URL is not set`: the app needs its database URL from the environment, and `run.sh` passes none. Add `-e DATABASE_URL=postgresql://postgres:pw@db/postgres` to `docker run`. The host `db` resolves because both containers are on the user-defined network `appnet`.
2. **The app runs but is unreachable.** The logs say `Listening at: http://127.0.0.1:8000`. Inside a container, `127.0.0.1` is the container's own loopback, and a published port arrives on the container's network interface, so nothing gets through. `ENV PORT=8000` in the `Dockerfile` (or `-e PORT=8000`) makes gunicorn bind `0.0.0.0:8000`.

Keep the URL in `run.sh`, not the image: it holds a password, and it differs between environments.
