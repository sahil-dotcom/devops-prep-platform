#!/bin/sh
# One JSON Result per line on stdout. Every run prints the same three ids, even when the build fails.
tag=lab:check
docker image rm -f "$tag" >/dev/null 2>&1
if docker build -q -t "$tag" . >/tmp/build.log 2>&1; then
  echo '{"id":"builds","title":"The image builds","pass":true}'
else
  tail -n 30 /tmp/build.log >&2
  echo '{"id":"builds","title":"The image builds","pass":false,"message":"docker build failed: see the log","file":"Dockerfile"}'
  echo '{"id":"under-30mb","title":"The image is under 30 MB","pass":false,"message":"not checked: the image does not build"}'
  echo '{"id":"prints-greeting","title":"It prints hello from the lab","pass":false,"message":"not checked: the image does not build"}'
  exit 0
fi

size=$(docker image inspect "$tag" --format '{{.Size}}')
mb=$(awk "BEGIN { printf \"%.1f\", $size / 1000000 }")
[ "$size" -lt 30000000 ] && p=true || p=false
echo "{\"id\":\"under-30mb\",\"title\":\"The image is under 30 MB\",\"pass\":$p,\"message\":\"$mb MB\",\"file\":\"Dockerfile\"}"

out=$(timeout 30 docker run --rm "$tag" 2>/tmp/run.log)
if [ "$out" = "hello from the lab" ]; then
  echo '{"id":"prints-greeting","title":"It prints hello from the lab","pass":true}'
else
  cat /tmp/run.log >&2
  echo '{"id":"prints-greeting","title":"It prints hello from the lab","pass":false,"message":"docker run printed something else; see the log"}'
fi
