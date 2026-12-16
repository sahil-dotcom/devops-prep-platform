#!/bin/sh
# The Example App with Postgres on a user-defined network. Every run prints the same three ids.
r() { echo "{\"id\":\"$1\",\"title\":\"$2\",\"pass\":$3${4:+,\"message\":\"$4\"}}"; }
docker rm -f st-app st-db >/dev/null 2>&1
docker network create st-net >/dev/null 2>&1
if docker build -q -t st-app . >/tmp/build.log 2>&1; then r builds "The image builds" true
else tail -n 30 /tmp/build.log >&2; r builds "The image builds" false; r health "/health returns ok" false "not built"; r items "Items are written and read" false "not built"; exit 0; fi

docker run -d --name st-db --network st-net -e POSTGRES_PASSWORD=pw postgres:16 >/dev/null
docker run -d --name st-app --network st-net -p 8000:8000 -e DATABASE_URL=postgresql://postgres:pw@st-db/postgres st-app >/dev/null
for _ in $(seq 60); do [ "$(wget -qO- http://localhost:8000/health 2>/dev/null)" = ok ] && break; sleep 1; done
if [ "$(wget -qO- http://localhost:8000/health 2>/dev/null)" = ok ]; then r health "/health returns ok" true
else docker logs st-app 2>&1 | tail -n 20 >&2; r health "/health returns ok" false; fi

items=
for _ in $(seq 60); do # Postgres may still be starting
  wget -qO- --header 'Content-Type: application/json' --post-data '{"name":"pen"}' http://localhost:8000/items >/dev/null 2>&1 &&
    items=$(wget -qO- http://localhost:8000/items 2>/dev/null) && break
  sleep 1
done
case "$items" in *'"name":"pen"'*) r items "Items are written and read" true ;; *) docker logs st-app 2>&1 | tail -n 20 >&2; r items "Items are written and read" false ;; esac
docker rm -f st-app st-db >/dev/null 2>&1
exit 0
