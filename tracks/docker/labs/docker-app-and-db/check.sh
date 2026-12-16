#!/bin/sh
# Looks at the running containers, whatever their names. Every run prints the same four ids.
r() { echo "{\"id\":\"$1\",\"title\":\"$2\",\"pass\":$3${4:+,\"message\":\"$4\"}}"; }
T_ITEMS="Items are written and read on localhost:8000"
T_VOLUME="Postgres keeps its data in a named volume"
T_NET="The app finds Postgres by name on a user-defined network"
T_RUN="Started with docker run, not Compose"
app=$(docker ps -q --filter ancestor=example-app | head -n 1)
db=$(docker ps -q --filter ancestor=postgres:16 | head -n 1)

item="check-$(date +%s)" items=
for _ in $(seq 30); do # Postgres may still be starting
  wget -qO- --header 'Content-Type: application/json' --post-data "{\"name\":\"$item\"}" http://localhost:8000/items >/dev/null 2>&1 &&
    items=$(wget -qO- http://localhost:8000/items 2>/dev/null) && break
  sleep 1
done
case "$items" in
  *"\"$item\""*) r items "$T_ITEMS" true ;;
  *) [ -n "$app" ] && docker logs "$app" 2>&1 | tail -n 20 >&2
     r items "$T_ITEMS" false "POST then GET /items on localhost:8000 did not return the new item" ;;
esac

if [ -z "$db" ]; then r volume "$T_VOLUME" false "no running container from postgres:16"
else
  src=$(docker inspect -f '{{range .Mounts}}{{if eq .Destination "/var/lib/postgresql/data"}}{{.Type}} {{.Name}}{{end}}{{end}}' "$db")
  case "$src" in
    "volume "*) if echo "${src#volume }" | grep -Eq '^[0-9a-f]{64}$'; then r volume "$T_VOLUME" false "the data is in an anonymous volume: give it a name with -v"
                else r volume "$T_VOLUME" true; fi ;;
    "") r volume "$T_VOLUME" false "nothing is mounted at /var/lib/postgresql/data" ;;
    *) r volume "$T_VOLUME" false "/var/lib/postgresql/data is a ${src%% *} mount, not a named volume" ;;
  esac
fi

nets() { docker inspect -f '{{range $k, $v := .NetworkSettings.Networks}}{{println $k}}{{end}}' "$1" | grep -vxE 'bridge|host|none|'; }
if [ -z "$app" ] || [ -z "$db" ]; then r network "$T_NET" false "the app and Postgres are not both running"
else
  shared=$(nets "$app" | grep -Fx "$(nets "$db")")
  url=$(docker inspect -f '{{range .Config.Env}}{{println .}}{{end}}' "$app" | sed -n 's/^DATABASE_URL=//p')
  host=$(echo "$url" | sed 's#^[a-z]*://##; s#.*@##; s#[:/?].*##')
  if [ -z "$shared" ]; then r network "$T_NET" false "the app and Postgres share no user-defined network"
  elif echo "$host" | grep -Eq '^[0-9.]+$'; then r network "$T_NET" false "DATABASE_URL uses the IP $host: use the Postgres container's name"
  else r network "$T_NET" true; fi
fi

if [ -z "$app" ] || [ -z "$db" ]; then r docker-run "$T_RUN" false "the app and Postgres are not both running"
elif docker inspect -f '{{index .Config.Labels "com.docker.compose.project"}}' "$app" "$db" | grep -q .; then r docker-run "$T_RUN" false "these containers were started by Compose"
else r docker-run "$T_RUN" true; fi
exit 0
