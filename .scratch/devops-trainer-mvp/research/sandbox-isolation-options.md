# Sandbox isolation options for a per-Lab Docker engine (Docker 29 in WSL2)

**The question:** each Lab runs in its own sandbox container with its own Docker engine. The host is Docker Engine 29 inside WSL2 (Ubuntu 24.04), not Docker Desktop. Should the prototype start with privileged `docker:dind`, `docker:dind-rootless`, or Sysbox (`sysbox-runc`)? And how do we avoid re-pulling base images for every Lab?

**Constraints:** single user, local only. The host has 16 GB, and WSL gets 8 GB and 4 CPUs. The sandbox must never touch the host's Docker socket.

Researched 2026-12-12. Most claims link to a primary source. Items marked **[unverified]** are my own estimates or inferences and have no source.

---

## TL;DR recommendation

1. **Start with Sysbox (`docker run --runtime=sysbox-runc docker:dind`).** It is the only option of the three that runs a nested Docker engine without `--privileged` and without the host socket. Root inside the sandbox maps to an unprivileged host user. It is also known to work on WSL2 with Docker Engine installed natively, though it is not officially supported there.
2. **Keep privileged `docker:dind` as a fallback behind a flag.** Use it only if Sysbox fails on the WSL kernel or on Docker 29. It is the most compatible option, but a sandbox escape there is close to escaping into the WSL distro, and from there into Windows through `/mnt/c` and interop.
3. **Skip `docker:dind-rootless` as a security tier.** Docker's own docs say it still needs `--privileged`. It only adds defense-in-depth inside a privileged container.
4. **Image caching:** run one long-lived `registry:2` pull-through cache container on a user-defined network and point each inner `dockerd` at it with `--registry-mirror`. For Lab images that are not on Docker Hub, use `docker save`/`docker load` from a tarball mounted read-only.
   - Never share one `/var/lib/docker` between sandboxes.
   - With Sysbox you can also bake images into the sandbox image (preloading).

---

## 1. Comparison

| | Privileged `docker:dind` | `docker:dind-rootless` | Sysbox (`sysbox-runc` + `docker:dind`) |
|---|---|---|---|
| Needs `--privileged` | Yes ([Docker Hub `docker`][hub]) | Yes: "`--privileged` is required for disabling seccomp, AppArmor, and mount masks" ([rootless tips][rl-tips]) | No ([Sysbox DinD][sb-dind]) |
| Host-escape risk | **High.** All capabilities and all host devices, and AppArmor/SELinux "allow the container nearly all the same access to the host" ([docker run ref][run]) | **Medium-high.** The outer container is still privileged. "Root in a nested container is not real root", which the docs call "defense-in-depth rather than a substitute for real isolation" ([hub]) | **Low-medium.** Always uses a user namespace, so container root "maps to an unprivileged user on the host". procfs and sysfs are partly virtualized, and mounts made at creation are immutable ([Sysbox security][sb-sec]). Caveats below. |
| WSL2 kernel compatibility | Works with stock WSL kernels (it is what most dind users run) **[unverified for 6.18 specifically, low risk]** | Needs user namespaces and `uidmap` inside the image; the image ships them | Not officially supported. Community-verified working in [sysbox#32][sb-wsl] (details in section 2) |
| Docker 29 host compatibility | Standard runc path | Standard runc path | No Sysbox doc or issue mentions Docker 29 or the containerd image store (section 2) **[must test]** |
| Cold start (empty inner cache) | dockerd start is a few seconds, plus pulls **[unverified estimate]** | Similar, plus rootlesskit setup **[unverified]** | Sysbox example: first sandbox 5.8 s, later ones about 1 s when inner images are preloaded and shared ([Sysbox images][sb-img]) |
| Memory footprint | One dockerd plus containerd per Lab, likely 100-200 MB idle **[unverified estimate]** | Same, plus rootlesskit and the network helper **[unverified]** | Same per Lab, plus host daemons `sysbox-mgr` and `sysbox-fs`, which run once and are shared **[size unverified]** |
| Share the nested image cache | Not through a shared `/var/lib/docker` (one daemon per data-root). Use a registry mirror or `docker load` | Same | One host dir per sandbox: "must only be mounted on a single system container at any given time". Preloaded layers are shared copy-on-write across sandboxes built from the same image ([Sysbox DinD][sb-dind], [Sysbox images][sb-img]) |

### Notes on host-escape risk in WSL2 specifically

- An escape from the sandbox lands in the WSL2 utility VM and distro. Microsoft's defaults then give that distro more reach:
  - Windows drives are automounted under `/mnt` (`[automount] enabled=true`).
  - Interop lets Linux launch Windows processes (`[interop] enabled=true`).

  So "host" here means the WSL distro and, from there, the Windows user's files ([WSL config][wslcfg]). A privileged sandbox is therefore one container breakout away from the Windows profile.
- Caveats for Sysbox:
  - Sysbox-CE uses **one shared ID mapping for all containers**. Sandbox-to-sandbox isolation is weaker than in Sysbox-EE, which gives each container its own 64K range ([Sysbox security][sb-sec]). That is acceptable for one user.
  - AppArmor profiles are ignored, and seccomp profiles can't be customized ([Sysbox security][sb-sec]).
  - Root inside a Sysbox container writes to bind mounts "as if it were the root user on the host" ([Sysbox storage][sb-stor]). So **bind-mount nothing writable from the host**, and never the host `/var/lib/docker` ([Sysbox DinD][sb-dind]).
- In every option, never run `docker:dind` with `--network=host`, because the inner daemon then manages iptables in the host namespace ([hub]). Use a per-Lab user-defined bridge network.

---

## 2. Sysbox on WSL2: known issues

Source: [nestybox/sysbox#32][sb-wsl], "Add support for running Sysbox on Windows (via WSL2)". The issue is closed. The original 2020 maintainer stance was "we only support native linux deployments".

- **Reported working (2024):** Sysbox v0.6.4 on Ubuntu 22.04 WSL2, kernel 5.15.146.1, with `systemd=true` in `/etc/wsl.conf`. A maintainer said a systemd container ran "perfectly".
- **`networkingMode=mirrored` breaks it.** With mirrored mode set, users saw "error loading seccomp filter into kernel ... device or resource busy". The failure went away after removing `networkingMode=mirrored`. Keep the default NAT mode. Related upstream issue: microsoft/WSL#9548.
- **No shiftfs on WSL kernels.** That is fine: Sysbox v0.6.1+ uses ID-mapped overlayfs lower layers on kernel ≥ 5.19, which "eliminates need for shiftfs" ([Sysbox releases][sb-rel], [distro compat][sb-distro]).
- **`/proc/sys/kernel/unprivileged_userns_clone` does not exist on WSL kernels.** Older installers checked for it. A maintainer confirmed in #32 that Microsoft's kernels enable unprivileged user namespaces through `max_user_namespaces`. A similar breakage on non-Ubuntu 6.6+ kernels is tracked in [sysbox#780][sb-780].
- **Docker Desktop is not an option.** Sysbox cannot be added to Docker Desktop except through its paid "Hardened Desktop" feature (#32, June 2025). Our setup avoids this because Docker Engine runs natively in WSL.
- **Install requirements** ([Sysbox install][sb-inst]):
  - systemd must be PID 1, so set `[boot] systemd=true` ([WSL config][wslcfg]).
  - Docker must not come from a snap.
  - The installer edits `daemon.json` (adds the runtime, `bip`, and `default-address-pools`) and may restart Docker. Remove containers first.
- **Release support:** Sysbox v0.7.1 added "Ubuntu 24.04 on kernel 6.8+" support, and v0.7.2 is the latest release ([Sysbox releases][sb-rel]). Neither the release notes nor the [distro compat][sb-distro] page mention WSL or Docker 29.

### Local kernel check

Checked 2026-12-12 on this machine; read-only commands, nothing installed:

- Kernel: `6.18.58.1-microsoft-standard-WSL2`.
- Enabled: `CONFIG_USER_NS`, `CONFIG_FUSE_FS` (sysbox-fs is FUSE-based), `CONFIG_OVERLAY_FS`, `CONFIG_SECCOMP`, and `CONFIG_BINFMT_MISC`.
- `max_user_namespaces` is 19646. cgroup v2 is in use. runc reports `idmap` mount support enabled.
- `unprivileged_userns_clone` is absent, as expected on WSL.
- Docker Server 29.10.0 with storage driver `overlay2`. That means the legacy graphdriver, not the containerd image store, which suggests an upgraded install rather than a fresh one.

Nothing found blocks Sysbox, but it has not been installed or run here.

### Docker 29 interaction risk

- Docker 29 makes the containerd image store the default **for fresh installs**, and it "isn't available with `userns-remap`" ([Docker 29 notes][d29], [containerd store][ctrd]).
- I found no Sysbox issue or doc about Docker 29 or the containerd image store.
- The host above is on `overlay2`, which is the path Sysbox has historically run on.
- **[unverified]** If a fresh install uses the containerd store and Sysbox misbehaves, set `"features": {"containerd-snapshotter": false}` in `daemon.json`. The containerd docs show only the `true` form, so this exact setting is unverified.

---

## 3. Avoiding re-pulls on every Lab

| Approach | How | Fits when | Gotchas |
|---|---|---|---|
| **Pull-through registry mirror** (recommended default) | One long-lived `registry:2` container with `proxy.remoteurl: https://registry-1.docker.io` and a named volume. Each inner daemon starts with `--registry-mirror=http://<mirror>:5000` or `registry-mirrors` in its `daemon.json`. The first pull fetches and stores; later pulls are served locally ([distribution mirror recipe][mirror], [Docker mirror doc][hub-mirror]) | Lab images come from Docker Hub | `registry-mirrors` "applies only to Docker Hub". One registry can mirror only one upstream, so GHCR or Quay need a second proxy instance or explicit `mirror/...` image refs. Enable `delete` for cache cleanup. Inner daemons still unpack layers, so this saves network, not unpack time. |
| **`docker save` / `docker load` tarball** | Build `lab-images.tar` once on the host. Mount it read-only into the sandbox and run `docker load -i /seed/lab-images.tar` at startup. Supports gzip, bzip2, xz and zstd, and `--platform` ([docker load][load]) | Offline use, non-Hub images, or pinned image sets | Every Lab pays a full load and unpack. With the containerd store and lazy pulls, `docker save` can silently produce an incomplete archive ([containerd store][ctrd]), so save from a fully pulled image. |
| **Preloaded sandbox image (Sysbox only)** | `docker build` or `docker commit` a sandbox image whose inner Docker already holds the images. Sandboxes from the same image share those layers copy-on-write, so storage goes "from O(n) to O(1)". Example timings: 5.8 s for the first sandbox, about 1 s after ([Sysbox images][sb-img]) | Sysbox path with a stable base image set | Applies only to preloaded images, not to images pulled at runtime. The image guide labels sharing as an EE feature in one place and says it is "enabled by default" in another, so verify on CE. |
| **Shared `/var/lib/docker` volume** | Do not use | Never | Sysbox: "must only be mounted on a single system container at any given time" ([Sysbox DinD][sb-dind]). Never mount the host's `/var/lib/docker`. Two dockerds on one data-root corrupt it **[general Docker rule; no single doc quote found]**. A *per-Lab* named volume at `/var/lib/docker` is fine and avoids overlay-on-overlay. |

---

## 4. Suggested first prototype

Untested sketch.

1. `/etc/wsl.conf`: set `[boot] systemd=true`. Keep `.wslconfig` `networkingMode` at the NAT default, and set `memory=8GB` and `processors=4` ([WSL config][wslcfg]).
2. Install the Sysbox `.deb` for Ubuntu 24.04, then confirm that `docker info` lists `sysbox-runc` ([Sysbox install][sb-inst]).
3. Create the mirror once:
   ```
   docker network create labnet
   docker run -d --name hubmirror --network labnet --restart unless-stopped -v hubcache:/var/lib/registry -e REGISTRY_PROXY_REMOTEURL=https://registry-1.docker.io registry:2
   ```
4. Create each Lab sandbox:
   ```
   docker run -d --runtime=sysbox-runc --network labnet --memory 1g --cpus 1 -v lab-<id>-docker:/var/lib/docker docker:dind --registry-mirror=http://hubmirror:5000
   ```
   Add no `--privileged`, no socket mount, and no host bind mounts. Then `docker volume rm lab-<id>-docker` at teardown.
5. If step 2 or 4 fails, run the same command with `--privileged` instead of `--runtime=sysbox-runc`. Label it in the UI as a weaker isolation tier.
6. Measure the following, because none of the per-Lab numbers above come from a primary source:
   - cold start (`docker run` until `docker info` succeeds inside)
   - idle RSS per sandbox
   - a pull of `alpine` through the mirror, cold versus warm

With roughly 1 GB per sandbox and the mirror, 8 GB of WSL memory should hold about 4-5 concurrent Labs **[estimate]**.

---

## Sources

- [hub] Docker Official Image `docker` (dind, dind-rootless): https://hub.docker.com/_/docker
- [rl-tips] Docker docs, Rootless mode tips ("Rootless Docker in Docker"): https://docs.docker.com/engine/security/rootless/tips/
- [run] Docker docs, Running containers (`--privileged`): https://docs.docker.com/engine/containers/run/
- [d29] Docker Engine 29 release notes: https://docs.docker.com/engine/release-notes/29/
- [ctrd] Docker docs, containerd image store: https://docs.docker.com/engine/storage/containerd/
- [load] Docker CLI, `docker image load`: https://docs.docker.com/reference/cli/docker/image/load/
- [hub-mirror] Docker docs, Mirror the Docker Hub library: https://docs.docker.com/docker-hub/image-library/mirror/
- [mirror] CNCF Distribution, Registry as a pull-through cache: https://distribution.github.io/distribution/recipes/mirror/
- [sb-dind] Sysbox user guide, Docker-in-Docker: https://github.com/nestybox/sysbox/blob/master/docs/user-guide/dind.md
- [sb-sec] Sysbox user guide, Security: https://github.com/nestybox/sysbox/blob/master/docs/user-guide/security.md
- [sb-img] Sysbox user guide, Images (preloading and sharing): https://github.com/nestybox/sysbox/blob/master/docs/user-guide/images.md
- [sb-stor] Sysbox user guide, Storage: https://github.com/nestybox/sysbox/blob/master/docs/user-guide/storage.md
- [sb-inst] Sysbox user guide, Install package: https://github.com/nestybox/sysbox/blob/master/docs/user-guide/install-package.md
- [sb-distro] Sysbox distro compatibility: https://github.com/nestybox/sysbox/blob/master/docs/distro-compat.md
- [sb-rel] Sysbox releases: https://github.com/nestybox/sysbox/releases
- [sb-wsl] nestybox/sysbox#32, WSL2 support: https://github.com/nestybox/sysbox/issues/32
- [sb-780] nestybox/sysbox#780, missing `unprivileged_userns_clone` on 6.6+: https://github.com/nestybox/sysbox/issues/780
- [wslcfg] Microsoft Learn, WSL advanced settings (`wsl.conf`, `.wslconfig`): https://learn.microsoft.com/en-us/windows/wsl/wsl-config

[hub]: https://hub.docker.com/_/docker
[rl-tips]: https://docs.docker.com/engine/security/rootless/tips/
[run]: https://docs.docker.com/engine/containers/run/
[d29]: https://docs.docker.com/engine/release-notes/29/
[ctrd]: https://docs.docker.com/engine/storage/containerd/
[load]: https://docs.docker.com/reference/cli/docker/image/load/
[hub-mirror]: https://docs.docker.com/docker-hub/image-library/mirror/
[mirror]: https://distribution.github.io/distribution/recipes/mirror/
[sb-dind]: https://github.com/nestybox/sysbox/blob/master/docs/user-guide/dind.md
[sb-sec]: https://github.com/nestybox/sysbox/blob/master/docs/user-guide/security.md
[sb-img]: https://github.com/nestybox/sysbox/blob/master/docs/user-guide/images.md
[sb-stor]: https://github.com/nestybox/sysbox/blob/master/docs/user-guide/storage.md
[sb-inst]: https://github.com/nestybox/sysbox/blob/master/docs/user-guide/install-package.md
[sb-distro]: https://github.com/nestybox/sysbox/blob/master/docs/distro-compat.md
[sb-rel]: https://github.com/nestybox/sysbox/releases
[sb-wsl]: https://github.com/nestybox/sysbox/issues/32
[sb-780]: https://github.com/nestybox/sysbox/issues/780
[wslcfg]: https://learn.microsoft.com/en-us/windows/wsl/wsl-config
