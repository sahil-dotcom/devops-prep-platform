#!/bin/sh
# Recreates the container, sends a burst of requests, then reads the logs. Every run prints the same three ids.
r() { echo "{\"id\":\"$1\",\"title\":\"$2\",\"pass\":$3${4:+,\"message\":\"$4\"}${5:+,\"file\":\"$5\"}}"; }
T_LIMIT="The memory limit stays at 128 MB, or is raised with a reason" T_OOM="No worker is OOM-killed during a burst of load"
T_BURST="Every request in the burst gets an answer"
timeout 120 docker compose up -d --force-recreate >/tmp/up.log 2>&1 || tail -n 20 /tmp/up.log >&2
app=$(docker compose ps -q app)

limit=$([ -n "$app" ] && docker inspect -f '{{.HostConfig.Memory}}' "$app")
mb=$((${limit:-0} / 1048576))
if [ -z "$app" ]; then r limit "$T_LIMIT" false "there is no running app container: see the log" compose.yaml
elif [ "$mb" = 0 ]; then r limit "$T_LIMIT" false "the container has no memory limit: keep one, so a leak cannot take the host down" compose.yaml
elif [ "$mb" -le 128 ]; then r limit "$T_LIMIT" true "$mb MB"
elif grep -B 2 -E '^[[:space:]]*mem_limit:' compose.yaml | grep -q '#'; then r limit "$T_LIMIT" true "raised to $mb MB, with a reason"
else r limit "$T_LIMIT" false "raised to $mb MB with no reason: say why in a comment just above mem_limit" compose.yaml
fi

ok=
[ -n "$app" ] && for _ in $(seq 30); do wget -q -O /dev/null http://127.0.0.1:8000/health 2>/dev/null && ok=1 && break; sleep 1; done
sleep 3 # let every worker boot and build its cache
rm -rf /tmp/burst && mkdir -p /tmp/burst
[ -n "$ok" ] && { for i in $(seq 40); do wget -q -T 10 -O "/tmp/burst/$i" http://127.0.0.1:8000/health 2>/dev/null & done; wait; }
sleep 2
answered=$(grep -lx ok /tmp/burst/* 2>/dev/null | wc -l)
kills=$([ -n "$app" ] && docker logs "$app" 2>&1 | grep -c 'was sent SIGKILL')
oom=$([ -n "$app" ] && docker inspect -f '{{.State.OOMKilled}}' "$app")
if [ -z "$ok" ]; then r no-oom "$T_OOM" false "not checked: /health does not answer on port 8000"
elif [ "${kills:-0}" != 0 ] || [ "$oom" = true ]; then docker logs "$app" 2>&1 | grep -m 3 'SIGKILL' >&2
  r no-oom "$T_OOM" false "the kernel OOM-killed workers $kills times: is the worker count sized to the memory limit?" compose.yaml
else r no-oom "$T_OOM" true
fi
if [ "$answered" = 40 ]; then r burst "$T_BURST" true
else r burst "$T_BURST" false "$answered of 40 requests got an answer" compose.yaml
fi
exit 0
