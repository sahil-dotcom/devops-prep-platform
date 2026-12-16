#!/bin/sh
# PROTOTYPE check: build /lab, then emit one JSON line per criterion.
cd /lab
if docker build -q -t lab:check . >/tmp/build.log 2>&1; then
  echo '{"criterion":"builds","pass":true}'
else
  echo '{"criterion":"builds","pass":false,"message":"docker build failed"}'; exit 1
fi
size=$(docker image inspect lab:check --format '{{.Size}}')
[ "$size" -lt 30000000 ] && p=true || p=false
echo "{\"criterion\":\"image under 30 MB\",\"pass\":$p,\"message\":\"$size bytes\"}"
out=$(docker run --rm lab:check)
[ "$out" = "hello from the lab" ] && p=true || p=false
echo "{\"criterion\":\"prints greeting\",\"pass\":$p}"
