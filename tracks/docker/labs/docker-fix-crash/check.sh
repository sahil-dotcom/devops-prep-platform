#!/bin/sh
# Looks at the running container app. Every run prints the same three ids.
r() { echo "{\"id\":\"$1\",\"title\":\"$2\",\"pass\":$3${4:+,\"message\":\"$4\"}${5:+,\"file\":\"$5\"}}"; }
T_RUN="The container app keeps running" T_HEALTH="/health answers on localhost:8000" T_ITEMS="/items works: the app reaches its database"
ok=
for _ in $(seq 15); do wget -q -O /dev/null http://localhost:8000/health 2>/dev/null && ok=1 && break; sleep 1; done

state=$(docker inspect -f '{{.State.Status}}' app 2>/dev/null)
if [ "$state" = running ]; then r running "$T_RUN" true
elif [ -z "$state" ]; then r running "$T_RUN" false "there is no container app: run sh run.sh" run.sh
else docker logs app 2>&1 | tail -n 20 >&2; r running "$T_RUN" false "the container is $state: see docker logs app" run.sh
fi

if [ -n "$ok" ]; then r health "$T_HEALTH" true
elif [ "$state" = running ]; then docker logs app 2>&1 | tail -n 20 >&2; r health "$T_HEALTH" false "the container runs but nothing answers on port 8000: where is gunicorn listening?" Dockerfile
else r health "$T_HEALTH" false "not checked: the container is not running"
fi

items=
[ -n "$ok" ] && for _ in $(seq 30); do wget -q -O /dev/null http://localhost:8000/items 2>/dev/null && items=1 && break; sleep 1; done
if [ -n "$items" ]; then r items "$T_ITEMS" true
elif [ -n "$ok" ]; then docker logs app 2>&1 | tail -n 20 >&2; r items "$T_ITEMS" false "GET /items fails: check DATABASE_URL" run.sh
else r items "$T_ITEMS" false "not checked: /health does not answer"
fi
exit 0
