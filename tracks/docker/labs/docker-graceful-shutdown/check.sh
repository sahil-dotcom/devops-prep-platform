#!/bin/sh
# Builds its own container, starts a 2 s request, and times docker stop. Every run prints the same three ids.
r() { echo "{\"id\":\"$1\",\"title\":\"$2\",\"pass\":$3${4:+,\"message\":\"$4\"}${5:+,\"file\":\"$5\"}}"; }
T_BUILD="The image builds" T_FAST="docker stop takes under 3 s" T_FLIGHT="A request in flight completes"
tag=lab:check name=lab-check
docker rm -f "$name" >/dev/null 2>&1
if docker build -q -t "$tag" . >/tmp/build.log 2>&1; then r builds "$T_BUILD" true
else
  tail -n 30 /tmp/build.log >&2
  r builds "$T_BUILD" false "docker build failed: see the log" Dockerfile
  r fast "$T_FAST" false "not checked: the image does not build"
  r in-flight "$T_FLIGHT" false "not checked: the image does not build"
  exit 0
fi

docker run -d --name "$name" -p 127.0.0.1::8000 -e DATABASE_URL=postgresql://unused/db "$tag" >/dev/null 2>/tmp/run.log
ok=
for _ in $(seq 20); do
  port=$(docker port "$name" 8000 2>/dev/null | head -n 1 | sed 's/.*://')
  [ -n "$port" ] && wget -q -O /dev/null "http://127.0.0.1:$port/health" 2>/dev/null && ok=1 && break
  sleep 1
done
if [ -z "$ok" ]; then
  cat /tmp/run.log >&2; docker logs "$name" 2>&1 | tail -n 20 >&2
  r fast "$T_FAST" false "not checked: the container does not answer /health on port 8000" Dockerfile
  r in-flight "$T_FLIGHT" false "not checked: the container does not answer /health on port 8000"
  docker rm -f "$name" >/dev/null 2>&1; exit 0
fi

rm -f /tmp/work.out
wget -q -O /tmp/work.out "http://127.0.0.1:$port/work" 2>/dev/null & req=$!
sleep 0.5
since=$(date +%s); docker stop "$name" >/dev/null
wait "$req"
# From the SIGTERM (docker events) to the process exit (State.FinishedAt). Docker's own teardown in this nested sandbox
# adds 1.5 to 2 s after the exit that no Dockerfile can remove, so neither wall-clock time nor the die event is used.
kill=$(docker events --since "$since" --until "$(($(date +%s) + 1))" --filter "container=$name" --filter event=kill \
  --format '{{.TimeNano}}' | head -n 1)
fin=$(docker inspect -f '{{.State.FinishedAt}}' "$name") # e.g. 2026-12-13T10:39:44.928590742Z
fin_s=$(date -u -d "$(echo "$fin" | cut -c 1-19 | tr T ' ')" +%s 2>/dev/null)
fin_frac=$(echo "$fin" | sed -nE 's/.*\.([0-9]+)Z$/\1/p')
took=$([ -n "$kill" ] && [ -n "$fin_s" ] && awk "BEGIN { printf \"%.1f\", $fin_s + 0.${fin_frac:-0} - $kill / 1e9 }")
code=$(docker inspect -f '{{.State.ExitCode}}' "$name")
if [ -z "$took" ]; then r fast "$T_FAST" false "could not time the stop from docker events and State.FinishedAt" Dockerfile
elif awk "BEGIN { exit !($took < 3) }"; then r fast "$T_FAST" true "$took s"
elif [ "$code" = 137 ]; then r fast "$T_FAST" false "$took s, then exit code 137: Docker gave up waiting and sent SIGKILL. Which process is PID 1?" Dockerfile
else r fast "$T_FAST" false "$took s (exit code $code)" Dockerfile
fi
if [ "$(cat /tmp/work.out 2>/dev/null)" = done ]; then r in-flight "$T_FLIGHT" true
else docker logs "$name" 2>&1 | tail -n 10 >&2; r in-flight "$T_FLIGHT" false "the /work request was cut off by the stop (exit code $code)" Dockerfile
fi
docker rm -f "$name" >/dev/null 2>&1
exit 0
