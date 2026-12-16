# Raise WSL to 8 GB / 4 CPUs and record the budget

Type: task
Status: resolved

## Question

What resource budget does the platform actually have once WSL is given more memory?

Checklist for the Learner (Windows-side, HITL):

1. Create or edit `%UserProfile%\.wslconfig`:
   ```
   [wsl2]
   memory=8GB
   processors=4
   ```
2. In PowerShell, run `wsl --shutdown`, then reopen the Ubuntu terminal.
3. Tell the agent, which then records `nproc`, `free -g` and `docker info` output here as the budget later tickets design against.

## Answer

Done by the Learner on 2026-12-12. The measured budget later tickets design against:

- **CPU**: 4 (`nproc`).
- **Memory**: 7.76 GiB total, about 7 GiB available when idle; 2 GiB swap.
- **Docker**: Engine 29.10.0, Compose v5.7.2, Buildx v0.39.0, `overlay2` on extfs, cgroup v2 with the systemd cgroup driver. Only `runc` is installed, so Sysbox still has to be installed for the prototype.
- **Kernel**: 6.18.58.1-microsoft-standard-WSL2, Ubuntu 24.04.5.
- **Disk**: about 880 GB free.
