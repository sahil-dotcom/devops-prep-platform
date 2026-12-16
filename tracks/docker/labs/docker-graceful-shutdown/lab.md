# Fix the slow, lossy shutdown

`/lab/Dockerfile` builds the Example App (in `/lab/app`) with one extra endpoint from `work.py`: `GET /work` takes 2 seconds and then answers `done`. The image runs as the container `app` on port 8000.

Every deploy restarts it, and every restart is slow: `docker stop app` takes more than 10 seconds. Requests that are in flight at that moment can be cut off. Find out why, and change the `Dockerfile` so that:

- `docker stop` takes **under 3 seconds**
- a `/work` request **in flight** when the stop begins still **completes**

Try it:

```sh
time docker stop app
docker rm app; docker build -t app . && docker run -d --name app -p 8000:8000 -e DATABASE_URL=postgresql://unused/db app
wget -qO- localhost:8000/work & sleep 0.5; time docker stop app; wait
```

Then press **Check**. The check builds its own container from the `Dockerfile`.
