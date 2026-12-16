```sh
docker network create appnet
docker volume create pgdata
docker run -d --name db --network appnet -v pgdata:/var/lib/postgresql/data -e POSTGRES_PASSWORD=pw postgres:16
docker run -d --name app --network appnet -p 8000:8000 -e PORT=8000 \
  -e DATABASE_URL=postgresql://postgres:pw@db/postgres example-app
```

A user-defined network runs Docker's embedded DNS, so `app` reaches the database as `db`. The default bridge has no name resolution: you would need container IPs, which change on every restart. The named volume `pgdata` outlives the container, so `docker rm -f db` and a new `docker run` with the same `-v` keeps the items. Without `-v`, `postgres:16`'s `VOLUME` gives you an anonymous volume that is hard to find again and easy to lose. `PORT=8000` makes gunicorn bind `0.0.0.0`, because a port published with `-p` cannot reach `127.0.0.1` inside the container.
