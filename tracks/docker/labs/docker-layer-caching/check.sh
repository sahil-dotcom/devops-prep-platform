#!/bin/sh
# One JSON Result per line on stdout. Every run prints the same four ids, even when the build fails.
r() { echo "{\"id\":\"$1\",\"title\":\"$2\",\"pass\":$3${4:+,\"message\":\"$4\"}${5:+,\"file\":\"$5\"}}"; }
T_BUILD="The image builds" T_HEALTH="The container answers /health on port 8000"
T_CACHE="After an app.py edit, pip install comes from the cache" T_IGNORE="The build context leaves out .git and __pycache__"
tag=lab:check name=lab-check
docker rm -f "$name" >/dev/null 2>&1
if docker build -q -t "$tag" . >/tmp/build.log 2>&1; then r builds "$T_BUILD" true
else
  tail -n 30 /tmp/build.log >&2
  r builds "$T_BUILD" false "docker build failed: see the log" Dockerfile
  for c in "health|$T_HEALTH" "cached|$T_CACHE" "ignored|$T_IGNORE"; do r "${c%%|*}" "${c#*|}" false "not checked: the image does not build"; done
  exit 0
fi

docker run -d --name "$name" -p 127.0.0.1::8000 -e DATABASE_URL=postgresql://unused/db "$tag" >/dev/null 2>/tmp/run.log
ok=
for _ in $(seq 20); do
  port=$(docker port "$name" 8000 2>/dev/null | head -n 1 | sed 's/.*://')
  [ -n "$port" ] && wget -q -O /dev/null "http://127.0.0.1:$port/health" 2>/dev/null && ok=1 && break
  sleep 1
done
if [ -n "$ok" ]; then r health "$T_HEALTH" true
else cat /tmp/run.log >&2; docker logs "$name" 2>&1 | tail -n 20 >&2; r health "$T_HEALTH" false "no answer from /health on port 8000: see the log" Dockerfile
fi
docker rm -f "$name" >/dev/null 2>&1

# Rebuild after an edit to app.py alone, then put app.py back.
cp app/app.py /tmp/app.py.orig
echo "# edited by the check at $(date +%s)" >> app/app.py
docker build --progress=plain -t "$tag" . >/tmp/rebuild.log 2>&1; built=$?
cp /tmp/app.py.orig app/app.py
step=$(sed -nE 's/^#([0-9]+) \[[^]]*\] RUN .*pip install.*/\1/p' /tmp/rebuild.log | head -n 1)
if [ "$built" != 0 ]; then tail -n 30 /tmp/rebuild.log >&2; r cached "$T_CACHE" false "the rebuild after an app.py edit failed: see the log" Dockerfile
elif [ -z "$step" ]; then r cached "$T_CACHE" false "the Dockerfile has no RUN pip install step" Dockerfile
elif grep -q "^#$step CACHED" /tmp/rebuild.log; then r cached "$T_CACHE" true
else r cached "$T_CACHE" false "pip install ran again after an edit to app.py alone: what does the step before it copy?" Dockerfile
fi

# The context as the builder sees it: copy all of it into a throwaway image and look inside.
if docker build -q -t lab:context -f - . >/tmp/probe.log 2>&1 <<'DOCKERFILE'
FROM python:3.12-slim
COPY . /ctx
DOCKERFILE
then
  left=$(docker run --rm lab:context find /ctx \( -name .git -o -name __pycache__ \) -prune | sed 's#^/ctx/##' | sort | tr '\n' ' ')
  if [ -z "$left" ]; then r ignored "$T_IGNORE" true
  else r ignored "$T_IGNORE" false "the context still holds: ${left% }" .dockerignore
  fi
else tail -n 30 /tmp/probe.log >&2; r ignored "$T_IGNORE" false "could not send the build context: is .dockerignore valid?" .dockerignore
fi
docker image rm -f lab:context >/dev/null 2>&1
exit 0
