# Containerise the Example App

`/lab/app` holds the Example App: a small Flask service (`app.py`), its pinned `requirements.txt`, and a `wheels/` folder with every package it needs. Write a `Dockerfile` in `/lab` that packages it.

The app is configured only through the environment:

- `DATABASE_URL` is required, or the app exits at startup. `/health` never touches the database, so any value works for this Lab.
- `PORT`: when it is set, gunicorn binds `0.0.0.0:$PORT`. Without it, gunicorn binds `127.0.0.1:8000`.

Start it with `gunicorn app:app`, run from the folder that holds `app.py`.

The check builds your image and runs it with `docker run -d -P -e DATABASE_URL=...`. `-P` publishes every port the image `EXPOSE`s. It passes when:

- the image builds
- the container is still running a few seconds later
- `GET /health` answers 200 on the published port

The sandbox has no internet: the base image `python:3.12-slim` is already pulled, and pip must install from `app/wheels`.

Try it in the terminal:

```sh
docker build -t lab .
docker run -d --name try -p 8000:8000 -e DATABASE_URL=postgresql://unused/db lab
wget -qO- localhost:8000/health
docker logs try; docker rm -f try
```

Then press **Check**.
