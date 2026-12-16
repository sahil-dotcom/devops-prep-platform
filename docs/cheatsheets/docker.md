# Docker cheatsheet

Covers every command and subcommand in `docker --help` (Docker 29.10), including `buildx`, `compose` and swarm. Flags were checked against each command's `--help`.

Most short commands also have a long form: `docker ps` = `docker container ls`, `docker rmi` = `docker image rm`, `docker build` = `docker buildx build`.

`<c>` = container name or ID · `<img>` = image `name:tag` · `$(docker ps -q)` = IDs of running containers

---

## 1. Info and setup

```bash
docker version                                  # client and engine versions
docker info                                     # engine details: storage driver, cgroups, counts
docker login [registry]                         # default Docker Hub
docker login -u <user> --password-stdin <registry> < token.txt  # log in, token from stdin (not in history)
docker logout [registry]                        # remove stored credentials
docker search nginx [--filter is-official=true] [--limit 5]  # search Docker Hub
docker --help                                   # list all commands
docker <cmd> --help                             # help for one command
docker -H ssh://user@host ps                    # talk to a remote engine
docker --context <name> ps                      # run one command against another context
```

## 2. Run containers

```bash
docker run <img>                                # create and start a container
docker run -d --name web -p 8080:80 nginx       # detached, named, host 8080 -> container 80
docker run -it --rm ubuntu bash                 # interactive, delete on exit
docker run -e KEY=val --env-file .env <img>     # env vars inline and from a file
docker run -v mydata:/data <img>                # named volume
docker run -v "$PWD":/app -w /app <img>         # bind mount + working dir
docker run --mount type=bind,src="$PWD",dst=/app,readonly <img>  # read-only bind mount, long syntax
docker run --tmpfs /tmp <img>                   # in-memory mount
docker run --network mynet --network-alias api <img>  # join a network with an extra DNS name
docker run --add-host host.docker.internal:host-gateway <img>  # /etc/hosts entry to reach the host
docker run --restart unless-stopped <img>       # no | on-failure[:N] | always | unless-stopped
docker run --memory 512m --cpus 1.5 --pids-limit 100 <img>  # limit memory, CPU, process count
docker run --ulimit nofile=1024:2048 <img>      # open-file limits (soft:hard)
docker run --user 1000:1000 <img>               # run as UID:GID
docker run --read-only --cap-drop ALL --cap-add NET_BIND_SERVICE <img>  # read-only fs, minimal capabilities
docker run --security-opt no-new-privileges <img>  # block setuid privilege escalation
docker run --privileged <img>                   # full host access (avoid)
docker run --device /dev/ttyUSB0 <img>          # pass one host device
docker run --gpus all <img>                     # give access to all GPUs
docker run --platform linux/amd64 <img>         # run image for another CPU arch (emulated)
docker run --pull always <img>                  # always | missing | never
docker run --init <img>                         # tiny init as PID 1 (signals, zombies)
docker run --entrypoint sh <img> -c "echo hi"   # override ENTRYPOINT
docker run --health-cmd "curl -f localhost/health" --health-interval 10s <img>  # health check at run time
docker run --stop-signal SIGTERM --stop-timeout 30 <img>  # signal and grace period on stop
docker run --log-driver json-file --log-opt max-size=10m <img>  # log driver with rotation
docker run --label env=dev <img>                # add a metadata label
docker run --pid host <img>                     # see host processes
docker run --ipc host <img>                     # share host shared memory
docker run --userns host <img>                  # disable user namespace remapping
docker run --sysctl net.core.somaxconn=1024 <img>  # set a namespaced kernel parameter
docker create --name web nginx                  # create without starting
```

## 3. Manage containers

```bash
docker ps                                       # running
docker ps -a                                    # all
docker ps -q                                    # IDs only
docker ps --filter status=exited --format "table {{.Names}}\t{{.Status}}"  # filter and format output
docker start <c>  |  docker start -ai <c>       # start, attach interactively
docker stop <c>                                 # SIGTERM, then SIGKILL after 10s
docker stop -t 30 <c>                           # 30s grace period before SIGKILL
docker restart <c>                              # stop, then start
docker kill <c>                                 # SIGKILL immediately
docker kill -s SIGHUP <c>                       # send a specific signal
docker pause <c>  |  docker unpause <c>         # freeze / thaw processes (cgroup freezer)
docker rm <c>  |  docker rm -f <c>              # remove / force-remove running
docker rm -v <c>                                # also remove anonymous volumes
docker rename <old> <new>                       # rename a container
docker update --memory 1g --cpus 2 --restart always <c>   # change limits live
docker wait <c>                                 # block until exit, print exit code
docker container prune [-f] [--filter until=24h]  # remove stopped containers
```

## 4. Debug and inspect containers

```bash
docker logs <c>                                 # print container output
docker logs -f --tail 100 --since 10m -t <c>    # follow, last 100, timestamps
docker exec -it <c> sh                          # shell into running container
docker exec -u root -w /tmp -e X=1 <c> cmd      # run as user, in a dir, with env
docker attach <c>                               # attach to main process (Ctrl-p Ctrl-q detaches)
docker inspect <c>                              # full JSON
docker inspect -f '{{.State.Status}}' <c>       # just the status
docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' <c>  # container IPs
docker inspect -f '{{json .State.Health}}' <c>  # health check results
docker top <c>                                  # processes inside
docker stats [--no-stream]                      # live CPU / mem / net / IO
docker port <c>                                 # port mappings
docker diff <c>                                 # files changed: A added, C changed, D deleted
docker events [--filter container=<c>] [--since 1h]  # live engine events
docker cp <c>:/path/file ./                     # container -> host
docker cp ./file <c>:/path/                     # host -> container
docker export <c> > fs.tar                      # container filesystem as tar (no layers, no metadata)
docker commit -m "msg" <c> <img>                # container -> new image (prefer Dockerfile)
```

## 5. Images

```bash
docker images                                   # list images
docker image ls                                 # same, long form
docker images -a                                # include intermediate images
docker images -q                                # IDs only
docker images --digests                         # show content digests
docker images --filter dangling=true            # untagged images
docker pull <img>                               # download an image
docker pull --platform linux/arm64 <img>        # pull for another CPU arch
docker pull --all-tags <name>                   # pull every tag of a repo
docker push <img>                               # upload image to a registry
docker tag <src> <registry>/<repo>:<tag>        # add a new name/tag to an image
docker rmi <img>                                # remove an image
docker rmi -f <img>                             # force remove (multiple tags or in use)
docker image prune                              # dangling only
docker image prune -a [--filter until=168h]     # all unused
docker history <img>  |  --no-trunc             # layers and the instruction that made each
docker image inspect <img>                      # image JSON: layers, env, cmd
docker save -o app.tar <img> [<img>...]         # images with layers and tags (move between hosts)
docker load -i app.tar                          # load images from a save tar
docker import fs.tar <img>                      # tar filesystem -> image (pairs with export)
```

**save/load vs export/import:** save keeps layers, tags and history; export flattens one container's filesystem and drops metadata (CMD, ENV, ...).

## 6. Build (BuildKit / buildx)

```bash
docker build -t <img> .                         # build from ./Dockerfile and tag
docker build -f path/Dockerfile -t <img> .      # use a Dockerfile elsewhere
docker build --build-arg VERSION=1.2 .          # set an ARG value
docker build --target builder .                 # stop at a multi-stage stage
docker build --no-cache .                       # ignore build cache
docker build --pull .                           # always pull newer base images
docker build --progress=plain .                 # full logs
docker build --secret id=npm,src=$HOME/.npmrc . # RUN --mount=type=secret,id=npm
docker build --ssh default .                    # RUN --mount=type=ssh
docker build --network host .                   # RUN steps use host network
docker build --label version=1.2 .              # add a label to the image
docker build --check .                          # run Dockerfile lint checks only
docker build --call outline  |  targets .       # print build args / stages
docker buildx build --platform linux/amd64,linux/arm64 -t <img> --push .  # multi-arch build and push
docker buildx build --load .                    # put result into local image store
docker buildx build --output type=local,dest=out .   # export files, not an image
docker buildx build --cache-from type=registry,ref=<img>:cache \
                    --cache-to type=registry,ref=<img>:cache,mode=max .  # share build cache via a registry
docker buildx build --sbom=true --provenance=mode=max .  # supply-chain attestations
docker buildx build --builder <name> .          # use a specific builder
docker bake  |  docker buildx bake [target]     # build many targets from docker-bake.hcl / compose
docker bake --print                             # show resolved bake config
```

### buildx / builder subcommands (`docker builder` = `docker buildx`)

```bash
docker buildx ls                                # builders
docker buildx create --name multi --driver docker-container --use  # new builder, make it default
docker buildx use <name>                        # switch default builder
docker buildx inspect [--bootstrap] <name>      # builder details (start it with --bootstrap)
docker buildx stop <name>                       # stop a builder
docker buildx rm <name>                         # delete a builder
docker buildx du                                # build cache disk usage
docker buildx prune [-a] [-f] [--keep-storage 10GB]  # delete build cache
docker builder prune                            # same, older spelling
docker buildx version                           # buildx version
docker buildx dial-stdio                        # proxy a builder over stdio
docker buildx imagetools inspect <img>          # manifest list / platforms in registry
docker buildx imagetools create -t <new> <src1> <src2>   # merge or retag manifests remotely
docker buildx history ls                        # list past builds
docker buildx history inspect [ref]             # details of a build
docker buildx history logs [ref]                # build logs
docker buildx history open [ref]                # open a build in Docker Desktop
docker buildx history trace [ref]               # OpenTelemetry trace of a build
docker buildx history export [ref] -o build.dockerbuild  # save a build record to a file
docker buildx history import - < build.dockerbuild  # load a build record into Docker Desktop
docker buildx history rm [ref]                  # delete a build record
docker buildx policy eval  |  test              # build policy evaluation
docker buildx replay                            # re-run a recorded build
docker buildx dap build                         # build with Debug Adapter Protocol (debugger)
```

## 7. Volumes

```bash
docker volume ls [--filter dangling=true]       # list volumes (unused only with filter)
docker volume create mydata                     # create a named volume
docker volume inspect mydata                    # Mountpoint on host
docker volume rm mydata                         # delete a volume
docker volume prune [-a]                        # -a includes named volumes
docker volume update <vol>                      # cluster volumes (swarm CSI) only
```

**Storage types:** named volume (Docker managed, best for data) · bind mount (host path, best for dev code) · tmpfs (memory only).

## 8. Networks

```bash
docker network ls                               # list networks
docker network create mynet                     # default driver: bridge
docker network create -d overlay --attachable myoverlay   # swarm, multi-host
docker network create --subnet 10.10.0.0/16 --gateway 10.10.0.1 mynet  # custom IP range
docker network create --internal backend        # no outside access
docker network connect [--alias db] mynet <c>   # attach a running container
docker network disconnect mynet <c>             # detach a container
docker network inspect mynet                    # details and attached containers
docker network rm mynet                         # delete a network
docker network prune                            # remove unused networks
```

**Drivers:** `bridge` (default, single host) · `host` (share host's network) · `none` · `overlay` (swarm) · `macvlan` / `ipvlan` (container gets LAN address). Containers on a user-defined bridge resolve each other by name; on the default bridge they don't.

## 9. System and cleanup

```bash
docker system df [-v]                           # disk used by images, containers, volumes, cache
docker system prune                             # stopped containers, unused networks, dangling images, cache
docker system prune -a --volumes                # everything unused, including volumes (destructive)
docker system info                              # = docker info
docker system events                            # = docker events
docker rm -f $(docker ps -aq)                   # remove every container
docker rmi $(docker images -q -f dangling=true)  # remove all untagged images
```

## 10. Docker Compose

```bash
docker compose up                               # create and start
docker compose up -d --build                    # detached, rebuild images
docker compose up --force-recreate --remove-orphans  # recreate all, remove services no longer in file
docker compose up --no-deps web                 # only web, not its depends_on
docker compose up --scale worker=3              # run 3 replicas of worker
docker compose up --wait                        # wait until services are healthy
docker compose up --watch                       # sync file changes (develop.watch)
docker compose up --abort-on-container-exit --exit-code-from tests   # CI test runs
docker compose up --pull always                 # always pull images first
docker compose up --no-start                    # create containers, don't start
docker compose up --renew-anon-volumes          # fresh anonymous volumes
docker compose up --menu                        # interactive shortcut menu
docker compose down                             # stop and remove containers + networks
docker compose down -v --rmi all                # also volumes and images
docker compose ps [-a]                          # list project containers
docker compose ls                               # all compose projects
docker compose logs -f [service]                # follow logs
docker compose exec web sh                      # shell in a running service
docker compose run --rm web pytest              # one-off container
docker compose build [--no-cache] [service]     # build service images
docker compose pull                             # pull service images
docker compose push                             # push service images
docker compose start [service]                  # start existing containers
docker compose stop [service]                   # stop, keep containers
docker compose restart [service]                # restart containers
docker compose pause [service]                  # freeze processes
docker compose unpause [service]                # resume frozen processes
docker compose kill [service]                   # SIGKILL containers
docker compose rm [-f] [service]                # remove stopped service containers
docker compose create                           # create containers without starting
docker compose attach <service>                 # attach to a service's main process
docker compose config                           # fully merged/resolved YAML
docker compose config --services                # list service names
docker compose config --volumes                 # list volume names
docker compose top                              # processes in each service
docker compose stats                            # live resource usage
docker compose events                           # live container events
docker compose port web 80                      # host port mapped to web:80
docker compose images                           # images used by services
docker compose volumes                          # volumes used by the project
docker compose cp web:/app/log.txt ./           # copy a file out of a service container
docker compose commit web <img>                 # service container -> image
docker compose export web -o fs.tar             # service container filesystem -> tar
docker compose scale worker=3                   # change replica count
docker compose wait <service>                   # block until it exits
docker compose watch                            # file sync / rebuild on change
docker compose publish <repo>                   # push compose app as an OCI artifact
docker compose bridge convert                   # compose -> Kubernetes manifests
docker compose bridge transformations list      # list conversion templates
docker compose bridge transformations create    # make a custom template
docker compose version                          # compose version
docker compose -f a.yml -f b.yml up             # merge files (later overrides earlier)
docker compose -p myproj up                     # project name
docker compose --profile debug up               # enable profiled services
docker compose --env-file .env.prod up          # use a different env file
```

## 11. Contexts (switch between engines)

```bash
docker context ls                               # list contexts
docker context show                             # current context
docker context create remote --docker "host=ssh://user@host"  # context for a remote engine over SSH
docker context use remote                       # switch context
docker context inspect <name>                   # context details
docker context update <name> --docker "host=..."  # change a context's endpoint
docker context rm <name>                        # delete a context
docker context export <name>                    # save context to a file
docker context import <name> <file>             # load context from a file
```

## 12. Manifests (multi-arch images)

```bash
docker manifest inspect <img>                   # show manifest and platforms
docker manifest create <list> <img-amd64> <img-arm64>  # build a list from per-arch images
docker manifest annotate <list> <img-arm64> --arch arm64  # set an entry's platform
docker manifest push <list>                     # push manifest list to registry
docker manifest rm <list>                       # delete local manifest list
```

Prefer `docker buildx imagetools` today.

## 13. Plugins (engine plugins)

```bash
docker plugin ls                                # list plugins
docker plugin install <plugin> [KEY=val]        # install a plugin
docker plugin enable <plugin>                   # turn plugin on
docker plugin disable <plugin>                  # turn plugin off
docker plugin set <plugin> KEY=val              # change a plugin setting
docker plugin upgrade <plugin> [remote]         # upgrade a plugin
docker plugin inspect <plugin>                  # plugin details
docker plugin rm <plugin>                       # remove a plugin
docker plugin push <plugin>                     # push plugin to a registry
docker plugin create <plugin> <dir>             # build plugin from rootfs + config.json
```

## 14. Swarm (orchestration)

```bash
docker swarm init [--advertise-addr <ip>]       # make this node a swarm manager
docker swarm join --token <token> <manager-ip>:2377  # join a swarm
docker swarm join-token worker|manager [--rotate]  # print or rotate the join command
docker swarm leave [--force]                    # leave swarm (--force for last manager)
docker swarm update --autolock=true             # require a key to unlock managers after restart
docker swarm unlock                             # unlock a locked manager
docker swarm unlock-key [--rotate]              # show or rotate the unlock key
docker swarm ca [--rotate]                      # show or rotate root CA

docker node ls                                  # list nodes
docker node ps <node>                           # tasks running on a node
docker node inspect <node>                      # node details
docker node promote <node>                      # worker -> manager
docker node demote <node>                       # manager -> worker
docker node update --availability drain|active|pause <node>  # drain moves tasks off the node
docker node update --label-add zone=a <node>    # label for placement constraints
docker node rm <node>                           # remove node from swarm

docker service create --name web --replicas 3 -p 80:80 nginx  # replicated service
docker service ls                               # list services
docker service ps web                           # tasks of a service
docker service inspect web                      # service details
docker service logs -f web                      # logs from all tasks
docker service scale web=5                      # change replica count
docker service update --image nginx:1.27 --update-parallelism 1 --update-delay 10s web  # rolling update
docker service rollback web                     # revert to previous spec
docker service rm web                           # delete a service

docker stack deploy -c compose.yaml mystack     # deploy a compose file as a stack
docker stack ls                                 # list stacks
docker stack services mystack                   # services in a stack
docker stack ps mystack                         # tasks in a stack
docker stack rm mystack                         # delete a stack
docker stack config -c compose.yaml             # merged config

echo "s3cret" | docker secret create db_pass -  # mounted at /run/secrets/db_pass
docker secret ls                                # list secrets
docker secret inspect <name>                    # secret metadata (not the value)
docker secret rm <name>                         # delete a secret
docker config create nginx_conf ./nginx.conf    # store a config file in swarm
docker config ls                                # list configs
docker config inspect <name>                    # config details
docker config rm <name>                         # delete a config
```

## 15. Dockerfile instructions

```dockerfile
# syntax=docker/dockerfile:1
FROM node:22-slim AS build                      # base image; AS names a stage
ARG VERSION=1.0                                 # build-time only variable
ENV NODE_ENV=production                         # runtime env var
WORKDIR /app
COPY package*.json ./                           # copy deps manifest first for layer caching
RUN --mount=type=cache,target=/root/.npm npm ci
COPY . .
RUN npm run build

FROM node:22-slim
WORKDIR /app
COPY --from=build --chown=node:node /app/dist ./dist
ADD https://example.com/file.tgz /tmp/          # like COPY, plus URLs and auto-extracts local tars
USER node                                       # don't run as root
EXPOSE 3000                                     # documentation only, doesn't publish
VOLUME /data
LABEL org.opencontainers.image.source="..."
HEALTHCHECK --interval=30s CMD curl -f http://localhost:3000/health || exit 1
STOPSIGNAL SIGTERM
SHELL ["/bin/bash", "-c"]
ONBUILD RUN echo "runs in child images"
ENTRYPOINT ["node"]                             # fixed executable
CMD ["dist/server.js"]                          # default args; overridden by docker run args
```

`.dockerignore` keeps files (`.git`, `node_modules`, `.env`) out of the build context.

## 16. Removed or experimental

- `docker trust` (Docker Content Trust) is not in this version.
- `docker checkpoint` (CRIU) works only with experimental mode enabled.
- `docker-compose` (v1, hyphen) is replaced by `docker compose` (v2 plugin).
- Docker Desktop adds `docker init`, `docker scout`, `docker debug`. They are not installed here.

## Interview quick answers

- **Image vs container:** an image is read-only layers; a container is an image plus a writable layer and a running process.
- **CMD vs ENTRYPOINT:** ENTRYPOINT is the executable; CMD gives default args. Arguments to `docker run` replace CMD.
- **COPY vs ADD:** use COPY. ADD also fetches URLs and unpacks tar files, which can surprise you.
- **Smaller images:** multi-stage builds, slim/distroless base, `.dockerignore`, combine RUN steps, clean package caches.
- **Layer caching:** put rarely changing steps (dependency install) before often changing ones (`COPY . .`).
- **Graceful shutdown:** `docker stop` sends SIGTERM to PID 1, then SIGKILL after the timeout. Use exec form (`["node","app.js"]`) or `--init` so the app actually gets the signal.
- **Data persistence:** use volumes; the container's writable layer goes away with `docker rm`.
- **Container networking:** use a user-defined bridge and talk by container name; `-p` publishes to the host.
- **Security:** non-root USER, `--read-only`, `--cap-drop ALL`, no `--privileged`, secrets via `--secret`/swarm secrets, not ENV or ARG.
