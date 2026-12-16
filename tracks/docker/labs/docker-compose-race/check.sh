#!/bin/sh
# Restarts the whole stack cold, then looks at what came up. Every run prints the same three ids.
r() { echo "{\"id\":\"$1\",\"title\":\"$2\",\"pass\":$3${4:+,\"message\":\"$4\"}${5:+,\"file\":\"$5\"}}"; }
T_HC="Postgres has a healthcheck, and it passes" T_DEP="The app waits for Postgres to be healthy"
T_COLD="After a cold start from an empty volume the app is up with no restarts"
# -v: on a warm volume Postgres is up in well under a second and the race rarely shows; initialising an empty one takes seconds, as in CI.
docker compose down -v >/tmp/down.log 2>&1
timeout 150 docker compose up -d >/tmp/up.log 2>&1 || tail -n 20 /tmp/up.log >&2
db=$(docker compose ps -aq db) app=$(docker compose ps -aq app)

hc=$([ -n "$db" ] && docker inspect -f '{{with .Config.Healthcheck}}{{join .Test " "}}{{end}}' "$db")
health=$([ -n "$db" ] && docker inspect -f '{{with .State.Health}}{{.Status}}{{end}}' "$db")
if [ -z "$db" ]; then r healthcheck "$T_HC" false "there is no db container: see the log" compose.yaml
elif [ -z "$hc" ] || [ "$hc" = NONE ]; then r healthcheck "$T_HC" false "the db service has no healthcheck" compose.yaml
elif [ "$health" = healthy ]; then r healthcheck "$T_HC" true
else docker inspect -f '{{range .State.Health.Log}}{{.Output}}{{end}}' "$db" | tail -n 5 >&2
  r healthcheck "$T_HC" false "Postgres is $health, not healthy: see the healthcheck's output in the log" compose.yaml
fi

# Compose records each dependency on the container as service:condition:restart.
waits= deps=$([ -n "$app" ] && docker inspect -f '{{index .Config.Labels "com.docker.compose.depends_on"}}' "$app")
case ",$deps" in
  *,db:service_healthy:*) waits=1; r depends "$T_DEP" true ;;
  *) [ -z "$app" ] && m="there is no app container: see the log" || m="depends_on starts the app when db has started, not when it is ready"
     r depends "$T_DEP" false "$m" compose.yaml ;;
esac

ok=
[ -n "$app" ] && for _ in $(seq 30); do wget -q -O /dev/null http://127.0.0.1:8000/items 2>/dev/null && ok=1 && break; sleep 1; done
restarts=$([ -n "$app" ] && docker inspect -f '{{.RestartCount}}' "$app")
if [ -z "$app" ]; then r cold "$T_COLD" false "not checked: there is no app container"
elif [ -z "$ok" ]; then docker logs "$app" 2>&1 | tail -n 20 >&2; r cold "$T_COLD" false "GET /items did not answer on port 8000 within 30 s: see the log"
elif [ "$restarts" != 0 ] && [ -n "$waits" ] && [ "$health" = healthy ]; then
  r cold "$T_COLD" false "the app waited for a healthy db and still crashed (RestartCount $restarts): does the healthcheck test a TCP connection, as the app makes?" compose.yaml
elif [ "$restarts" != 0 ]; then r cold "$T_COLD" false "the app crashed while Postgres was starting: its RestartCount is $restarts" compose.yaml
else r cold "$T_COLD" true
fi
exit 0
