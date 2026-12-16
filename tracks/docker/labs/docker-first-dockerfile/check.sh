#!/bin/sh
# One JSON Result per line on stdout. Every run prints the same three ids, even when the build fails.
r() { echo "{\"id\":\"$1\",\"title\":\"$2\",\"pass\":$3${4:+,\"message\":\"$4\"}${5:+,\"file\":\"$5\"}}"; }
tag=lab:check name=lab-check
docker rm -f "$name" >/dev/null 2>&1
docker image rm -f "$tag" >/dev/null 2>&1
if docker build -q -t "$tag" . >/tmp/build.log 2>&1; then r builds "The image builds" true
else
  tail -n 30 /tmp/build.log >&2
  r builds "The image builds" false "docker build failed: see the log" Dockerfile
  r runs "The container keeps running" false "not checked: the image does not build"
  r health "/health answers 200 on the published port" false "not checked: the image does not build"
  exit 0
fi

docker run -d --name "$name" -P -e DATABASE_URL=postgresql://unused/db "$tag" >/dev/null 2>/tmp/run.log
port= ok=
for _ in $(seq 20); do
  port=$(docker port "$name" 2>/dev/null | head -n 1 | sed 's/.*://')
  [ -n "$port" ] && wget -q -O /dev/null "http://localhost:$port/health" 2>/dev/null && ok=1 && break
  sleep 1
done

if [ "$(docker inspect -f '{{.State.Running}}' "$name" 2>/dev/null)" = true ]; then r runs "The container keeps running" true
else
  cat /tmp/run.log >&2; docker logs "$name" 2>&1 | tail -n 20 >&2
  r runs "The container keeps running" false "the container exited: see its logs" Dockerfile
fi
if [ -n "$ok" ]; then r health "/health answers 200 on the published port" true
elif [ -z "$port" ]; then r health "/health answers 200 on the published port" false "no port is published: EXPOSE the port the app listens on" Dockerfile
else docker logs "$name" 2>&1 | tail -n 20 >&2; r health "/health answers 200 on the published port" false "no answer on the published port: is gunicorn bound to 0.0.0.0?" Dockerfile
fi
docker rm -f "$name" >/dev/null 2>&1
exit 0
