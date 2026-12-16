#!/bin/sh
# One JSON Result per line on stdout. Every run prints the same six ids, even when the build fails.
r() { echo "{\"id\":\"$1\",\"title\":\"$2\",\"pass\":$3${4:+,\"message\":\"$4\"}${5:+,\"file\":\"$5\"}}"; }
T_BUILD="The image builds" T_SIZE="The image is under 200 MB" T_USER="The app runs as a non-root user"
T_WORKS="/health answers on port 8000 and private_pkg is installed" T_CLEAN="The token is in no layer and no history entry"
T_SECRET="The build needs no --build-arg: the token comes in as a secret"
tag=lab:check name=lab-check
token=$(cat /lab/index-token.txt 2>/dev/null)
[ -n "$token" ] || { echo "/lab/index-token.txt is missing or empty: Reset the Lab" >&2; token=missing-token; }
docker rm -f "$name" >/dev/null 2>&1
docker image rm -f "$tag" >/dev/null 2>&1
if docker build -q --secret id=index_token,src=/lab/index-token.txt --build-arg INDEX_TOKEN="$token" -t "$tag" . >/tmp/build.log 2>&1; then r builds "$T_BUILD" true
else
  tail -n 30 /tmp/build.log >&2
  r builds "$T_BUILD" false "docker build failed: see the log" Dockerfile
  for c in "small|$T_SIZE" "non-root|$T_USER" "works|$T_WORKS" "clean|$T_CLEAN" "secret|$T_SECRET"; do r "${c%%|*}" "${c#*|}" false "not checked: the image does not build"; done
  exit 0
fi

# docker save gives every layer and the config. Layers are gzip blobs; the rest is JSON.
rm -rf /tmp/save && mkdir -p /tmp/save && docker save "$tag" | tar -C /tmp/save -x
bytes=0 leaks=0
for f in /tmp/save/blobs/sha256/*; do
  if gzip -t "$f" 2>/dev/null; then
    bytes=$((bytes + $(gzip -dc "$f" | wc -c)))
    gzip -dc "$f" | grep -qaF "$token" && leaks=$((leaks + 1))
  else grep -qaF "$token" "$f" && leaks=$((leaks + 1)); fi
done
rm -rf /tmp/save
mb=$((bytes / 1000000))
[ "$bytes" -lt 200000000 ] && r small "$T_SIZE" true "$mb MB" || r small "$T_SIZE" false "$mb MB of uncompressed layers" Dockerfile

uid=$(docker run --rm --entrypoint python "$tag" -c 'import os; print(os.getuid())' 2>/tmp/uid.log)
if [ -z "$uid" ]; then cat /tmp/uid.log >&2; r non-root "$T_USER" false "could not run python in the image: see the log" Dockerfile
elif [ "$uid" = 0 ]; then r non-root "$T_USER" false "the container runs as root (uid 0): add a user and switch to it with USER" Dockerfile
else r non-root "$T_USER" true "uid $uid"
fi

docker run -d --name "$name" -p 127.0.0.1::8000 -e DATABASE_URL=postgresql://unused/db "$tag" >/dev/null 2>/tmp/run.log
ok=
for _ in $(seq 20); do
  port=$(docker port "$name" 8000 2>/dev/null | head -n 1 | sed 's/.*://')
  [ -n "$port" ] && wget -q -O /dev/null "http://127.0.0.1:$port/health" 2>/dev/null && ok=1 && break
  sleep 1
done
if [ -z "$ok" ]; then cat /tmp/run.log >&2; docker logs "$name" 2>&1 | tail -n 20 >&2; r works "$T_WORKS" false "no answer from /health on port 8000: see the log" Dockerfile
elif ! docker exec "$name" python -c 'import private_pkg' 2>/dev/null; then r works "$T_WORKS" false "private_pkg is not installed: install-private.sh has to run" Dockerfile
else r works "$T_WORKS" true
fi
docker rm -f "$name" >/dev/null 2>&1

hist=$(docker history --no-trunc --format '{{.CreatedBy}}' "$tag" | grep -cF "$token")
# The config blob holds the history too, so a history leak also counts as one blob.
files=$((leaks - (hist > 0 ? 1 : 0)))
where=
[ "$hist" -gt 0 ] && where="history entries: $hist"
[ "$files" -gt 0 ] && where="${where:+$where and }layers: $files (a file holds it)"
if [ -z "$where" ]; then r clean "$T_CLEAN" true
else r clean "$T_CLEAN" false "the token is in $where: see docker history --no-trunc" Dockerfile
fi

# The same build with the token only as a secret. Steps that do not use the build argument come from the cache.
if docker build -q --secret id=index_token,src=/lab/index-token.txt -t lab:check-secret . >/tmp/secret.log 2>&1; then r secret "$T_SECRET" true
else tail -n 15 /tmp/secret.log >&2; r secret "$T_SECRET" false "without --build-arg INDEX_TOKEN the build fails: use a secret mount, id index_token" Dockerfile
fi
docker image rm -f lab:check-secret >/dev/null 2>&1
exit 0
