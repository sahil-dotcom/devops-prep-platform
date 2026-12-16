#!/usr/bin/env bash
# PROTOTYPE, throwaway. Measures one per-Lab DinD sandbox.
# Usage: ./measure.sh sysbox|privileged
set -euo pipefail
MODE=${1:?sysbox or privileged}
cd "$(dirname "$0")"
LAB=proto-lab
if [ "$MODE" = sysbox ]; then ISO=(--runtime=sysbox-runc); else ISO=(--privileged); fi

docker network inspect labnet >/dev/null 2>&1 || docker network create labnet >/dev/null
docker inspect hubmirror >/dev/null 2>&1 || docker run -d --name hubmirror --network labnet \
  --restart unless-stopped -v hubcache:/var/lib/registry \
  -e REGISTRY_PROXY_REMOTEURL=https://registry-1.docker.io registry:2 >/dev/null

now() { date +%s.%N; }
since() { echo "$(now) - $1" | bc | xargs printf '%.1fs'; }
start_lab() {
  docker run -d --name $LAB "${ISO[@]}" --network labnet --memory 1g --cpus 1 \
    -v $LAB-docker:/var/lib/docker docker:dind \
    --registry-mirror=http://hubmirror:5000 --insecure-registry=hubmirror:5000 >/dev/null
  until docker exec $LAB docker info >/dev/null 2>&1; do sleep 0.2; done
}
teardown() { docker rm -f $LAB >/dev/null 2>&1 || true; docker volume rm $LAB-docker >/dev/null 2>&1 || true; }
mem() { docker stats --no-stream --format '{{.MemUsage}}' $LAB | cut -d/ -f1; }
peak_during() { # run "$@", sample sandbox memory each second, print peak
  local f; f=$(mktemp); ( while :; do mem >>"$f"; sleep 1; done ) & local s=$!
  "$@"; kill $s; sort -h "$f" | tail -1; rm -f "$f"; }
lab_run() { # copy Lab files in (as the editor would) and run setup + check
  # docker cp fails under Sysbox ("mkdirat var/lib/docker: directory not empty"), so stream a tar through exec
  tar -C lab -c . | docker exec -i $LAB sh -c 'mkdir -p /opt/lab && tar -C /opt/lab -x'
  docker exec $LAB sh /opt/lab/setup.sh
  docker exec -i $LAB sh -c 'cat > /lab/Dockerfile' < lab/solution.Dockerfile  # the Learner's fix
  docker exec $LAB sh /opt/lab/check.sh
}

teardown
echo "== mode: $MODE"
t=$(now); start_lab; echo "cold start to docker info: $(since $t)"
sleep 10; echo "idle RAM: $(mem)"
t=$(now); echo "peak RAM during setup+multi-stage build (cold mirror?): $(peak_during lab_run)"; echo "  took $(since $t)"
t=$(now); teardown; start_lab; echo "reset (rm + volume rm + start): $(since $t)"
t=$(now); echo "peak RAM, second run (warm mirror): $(peak_during lab_run)"; echo "  took $(since $t)"
echo "host free: $(free -h | awk '/Mem/{print $7}') available"
teardown
