# One Sysbox container with its own Docker engine per Lab attempt

Each Lab attempt runs in a throwaway `docker:dind` container started with `--runtime=sysbox-runc`. It gets its own named volume at `/var/lib/docker`, a 1 GB memory, 1 CPU and 1024-process cap, and a user-defined `labnet` bridge shared with one `registry:2` pull-through cache. It has no `--privileged`, no host Docker socket and no writable host bind mounts. Privileged `docker:dind` stays as a fallback behind a flag, labelled in the UI as weaker isolation.

We chose Sysbox because it is the only option that runs a nested engine without `--privileged`. A breakout from a privileged sandbox reaches the WSL distro and, through `/mnt/c`, the Windows profile. The prototype also showed Sysbox is faster and lighter on this host: about 8 s to a prompt against 11-33 s, about 9 s to reset, and about 150 MiB peak during a multi-stage build against 354-486 MiB.

## Consequences

- Sysbox CE 0.7.2 is a host install step (`.deb`, needs sudo, needs systemd and no existing containers). It is not officially supported on WSL2, and WSL must stay on NAT networking: `networkingMode=mirrored` breaks it.
- `docker cp` and the Engine API archive upload fail against these containers. Files move in and out as a tar stream over `docker exec -i`.
- A check that builds images takes about 75 s on 1 CPU. The Learner accepted this for the MVP.

Evidence: [prototype ticket](../../.scratch/devops-trainer-mvp/issues/05-sandbox-prototype.md), [isolation research](../../.scratch/devops-trainer-mvp/research/sandbox-isolation-options.md).
