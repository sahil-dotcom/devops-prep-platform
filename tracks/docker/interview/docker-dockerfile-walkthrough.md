---
id: docker-dockerfile-walkthrough
track: docker
level: beginner
title: Walk me through your Dockerfile line by line
fromLab: docker-first-dockerfile
file: Dockerfile
---
Here is the Dockerfile you wrote to containerise the Example App. Walk me through it line by line: what each instruction does and why it is there.

## Key points
- `FROM` picks the base image; a slim variant has the same Python with far fewer packages, so a smaller image and attack surface.
- `WORKDIR` sets the directory later instructions and the running process use, creating it if needed.
- `COPY` brings files from the build context into the image; only what the app needs should be copied.
- `RUN pip install` happens at build time and its result is saved as a layer; `--no-cache-dir` keeps pip's cache out of it.
- Dependencies are copied and installed before the app code so a code change does not reinstall them.
- `ENV PORT` sets configuration through the environment; `EXPOSE` only documents the port and publishes nothing.
- `CMD` in exec form (a JSON array) runs the app directly as PID 1 so it receives signals.
- The app must listen on `0.0.0.0`, not `127.0.0.1`, or the published port cannot reach it.

## Model answer
`FROM python:3.12-slim` starts from the official Python image in its slim variant: the same interpreter without compilers and build headers I do not need, because the dependencies come as prebuilt wheels. `WORKDIR /app` makes `/app` the directory for every later instruction and for the running process.

I copy `requirements.txt` and the wheels first and run `pip install --no-cache-dir --no-index` on their own, then copy `app.py`. Each instruction is a layer and Docker caches it, so editing the app reuses the install layer instead of reinstalling everything. `--no-cache-dir` stops pip from leaving its download cache in the layer.

`ENV PORT=8000` is how the app is configured: it reads `PORT` and `DATABASE_URL` from the environment, so one image runs anywhere. `EXPOSE 8000` is documentation; the port is actually reachable only when I publish it with `docker run -p 8000:8000`.

`CMD ["gunicorn", "app:app"]` is the exec form, so gunicorn runs directly as PID 1 and gets `SIGTERM` on `docker stop`. Because `PORT` is set, gunicorn binds `0.0.0.0:8000`; without it, it would bind `127.0.0.1` and be reachable only from inside the container.

## Follow-ups
### What is the difference between `CMD` and `ENTRYPOINT`?
`ENTRYPOINT` is the executable that always runs; `CMD` is the default command, or the default arguments to the `ENTRYPOINT`. Arguments after the image name in `docker run` replace `CMD` and leave `ENTRYPOINT` alone.

### What is the difference between `COPY` and `ADD`?
`ADD` also fetches URLs and unpacks local tar archives. That hidden behaviour is a surprise, so `COPY` is preferred unless you need it.

### Why `EXPOSE` if it publishes nothing?
It records which port the image listens on, for people and tools: `docker run -P` publishes every exposed port to a random host port, and `docker inspect` shows it.

### Why not run as root?
By default the process is root inside the container. If the app is compromised, the attacker is root, one kernel or runtime bug away from the host. Add a user and `USER` it, as the hardening Lab does.
