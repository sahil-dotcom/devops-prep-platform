# Throwaway helpers for the offline preload task. Source me.
IMAGES="python:3.12 python:3.12-slim golang:1.23-alpine alpine:3.20 postgres:16"
now() { date +%s.%N; }
since() { echo "$(now) - $1" | bc | xargs printf '%.1fs'; }
start_box() { # $1 name, $2 network
  docker rm -f $1 >/dev/null 2>&1; docker volume rm $1-docker >/dev/null 2>&1
  docker run -d --name $1 --runtime=sysbox-runc --network $2 --memory 1g --cpus 1 \
    -v $1-docker:/var/lib/docker docker:dind \
    --registry-mirror=http://hubmirror:5000 --insecure-registry=hubmirror:5000 >/dev/null
  until docker exec $1 docker info >/dev/null 2>&1; do sleep 0.2; done; }
stop_box() { docker rm -f $1 >/dev/null 2>&1; docker volume rm $1-docker >/dev/null 2>&1; true; }
put_dir() { tar -C "$2" -c . | docker exec -i $1 sh -c "mkdir -p $3 && tar -C $3 -x"; } # box src dest
