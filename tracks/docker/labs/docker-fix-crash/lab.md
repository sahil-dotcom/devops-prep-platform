# Fix the crashing container

`/lab` holds a `Dockerfile` for the Example App (in `/lab/app`) and `run.sh`, which rebuilds the image and starts it as the container `app`, published on port 8000. Postgres is already running as the container `db` on the network `appnet` (user `postgres`, password `pw`).

The app was started with `sh run.sh`, and it does not stay up. Find out why and fix it, so that:

- the container `app` keeps running
- `GET /health` answers on `localhost:8000`
- `GET /items` works, so the app reaches its database

There may be more than one problem. Edit the `Dockerfile` and `run.sh`, run `sh run.sh` again, and see what changed.

Useful commands: `docker ps -a`, `docker logs app`, `docker inspect app`, `wget -qO- localhost:8000/health`.

Then press **Check**. The check looks at the running container: run `sh run.sh` after your last edit.
