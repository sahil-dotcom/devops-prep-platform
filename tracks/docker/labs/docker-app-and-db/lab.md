# Run the app with its database

The image `example-app` is already built from the Example App in `/lab/app`. It stores items in Postgres: `POST /items` with `{"name": "..."}` adds one, and `GET /items` lists them.

Using only `docker run` (and `docker network` and `docker volume`), no Compose, start:

- a **Postgres** container from `postgres:16`, keeping its data in a **named volume**
- the **app** from `example-app`, published on **port 8000**

Both go on a **user-defined network**, and the app finds the database **by its container name**.

The app is configured only through the environment:

- `DATABASE_URL`, e.g. `postgresql://postgres:<password>@<host>/postgres`. Required, or the app exits at startup.
- `PORT`: when it is set, gunicorn binds `0.0.0.0:$PORT`. Without it, gunicorn binds `127.0.0.1:8000`.

`postgres:16` needs `POSTGRES_PASSWORD` to start.

You can write the commands in `run.sh` and run `sh run.sh`, or type them in the terminal. To start over, `docker rm -f` the containers. Try the app:

```sh
wget -qO- --header 'Content-Type: application/json' --post-data '{"name":"pen"}' localhost:8000/items
wget -qO- localhost:8000/items
```

Then press **Check**.
