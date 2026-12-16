#!/usr/bin/env bash
# Throwaway: measure Docker Track Lab steps with no internet. The mirror and a local pip index sit on an --internal network.
set -uo pipefail
cd "$(dirname "$0")"; . ./lib.sh
docker network inspect labnet-offline >/dev/null 2>&1 || docker network create --internal labnet-offline >/dev/null
docker network connect labnet-offline hubmirror 2>/dev/null; docker network disconnect labnet hubmirror 2>/dev/null
trap 'docker network connect labnet hubmirror 2>/dev/null; docker network disconnect labnet-offline hubmirror 2>/dev/null; docker rm -f pypi >/dev/null 2>&1; stop_box off' EXIT
docker rm -f pypi >/dev/null 2>&1
docker run -d --name pypi --network labnet-offline -v "$PWD/wheels":/data/packages:ro pypiserver/pypiserver:latest run -a . -P . >/dev/null
echo "== internet from sandbox network (expect failure):"; docker run --rm --network labnet-offline alpine wget -q -T 3 -O /dev/null https://pypi.org && echo "  ONLINE?!" || echo "  offline ok"
t=$(now); start_box off labnet-offline; echo "sandbox to prompt: $(since $t)"
for i in $IMAGES; do t=$(now); docker exec off docker pull -q $i >/dev/null 2>&1 && echo "pull $i: $(since $t)" || echo "pull $i: FAILED"; done
t=$(now); docker exec off docker pull -q gcr.io/distroless/static-debian12 >/dev/null 2>&1 && echo "pull distroless: $(since $t)" || echo "pull distroless: FAILED"
stop_box off; start_box off labnet-offline
put_dir off app /lab; put_dir off wheels /lab/wheels
docker exec -i off sh -c 'cat > /lab/Dockerfile.wheels' < Dockerfile.wheels; docker exec -i off sh -c 'cat > /lab/Dockerfile.index' < Dockerfile.index
echo "== fresh sandbox, python:3.12-slim pulled from mirror during build"
t=$(now); docker exec off sh -c 'cd /lab && docker build -q -f Dockerfile.wheels -t app:w . >/tmp/b.log 2>&1' && echo "build, vendored wheels: $(since $t)" || { echo "build wheels FAILED"; docker exec off tail -5 /tmp/b.log; }
t=$(now); docker exec off sh -c 'cd /lab && docker build -q -f Dockerfile.index -t app:i . >/tmp/b.log 2>&1' && echo "build, local index by name: $(since $t)" || { echo "build index by name FAILED:"; docker exec off tail -3 /tmp/b.log; }
ip=$(docker inspect pypi --format '{{(index .NetworkSettings.Networks "labnet-offline").IPAddress}}')
t=$(now); docker exec off sh -c "cd /lab && docker build -q --add-host pypi:$ip -f Dockerfile.index -t app:i . >/tmp/b.log 2>&1" && echo "build, local index via --add-host: $(since $t)" || { echo "build index add-host FAILED:"; docker exec off tail -3 /tmp/b.log; }
docker exec off sh -c 'echo "# edit" >> /lab/app.py'
t=$(now); docker exec off sh -c 'cd /lab && docker build -q -f Dockerfile.wheels -t app:w . >/dev/null' && echo "rebuild after app.py edit (cached deps): $(since $t)"
docker exec off docker image ls app --format '  {{.Tag}} {{.Size}}'
echo "== Compose stack (app + postgres:16), cold"
docker exec off sh -c 'cd /lab && cp Dockerfile.wheels Dockerfile && docker compose down -v >/dev/null 2>&1'
t=$(now); docker exec off sh -c 'cd /lab && docker compose up -d --wait >/tmp/c.log 2>&1' && echo "compose up --wait: $(since $t)" || { echo "compose FAILED"; docker exec off tail -5 /tmp/c.log; }
t=$(now); until docker exec off wget -qO- http://localhost:8000/health >/dev/null 2>&1; do sleep 0.5; [ "$(since $t | tr -d s | cut -d. -f1)" -gt 30 ] && break; done; echo "app /health ok after: $(since $t)"
docker exec off sh -c 'wget -qO- --header "Content-Type: application/json" --post-data "{\"name\":\"a\"}" http://localhost:8000/items; wget -qO- http://localhost:8000/items'; echo
docker stats --no-stream --format 'sandbox mem with stack up: {{.MemUsage}}' off
echo "== Go multi-stage (prototype Lab)"
stop_box off; start_box off labnet-offline
tar -C ../prototype-sandbox/lab -c . | docker exec -i off sh -c 'mkdir -p /opt/lab && tar -C /opt/lab -x'
t=$(now); docker exec off sh /opt/lab/setup.sh >/dev/null; docker exec -i off sh -c 'cat > /lab/Dockerfile' < ../prototype-sandbox/lab/solution.Dockerfile
docker exec off sh /opt/lab/check.sh; echo "setup + check (Go multi-stage): $(since $t)"
t=$(now); docker exec off sh /opt/lab/check.sh >/dev/null; echo "second check (warm build cache): $(since $t)"
echo "mirror cache size: $(docker run --rm -v hubcache:/r alpine du -sh /r | cut -f1)"; echo "wheels: $(du -sh wheels | cut -f1)"
