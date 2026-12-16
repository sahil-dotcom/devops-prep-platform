# 20: MVP acceptance run

**What to build:** The Learner confirms the MVP is done on the real app.

Source: [the MVP spec](../../devops-trainer-mvp/spec.md).

**Blocked by:** 05 (Check files as you type), 06 (Reset, setup failure and Retry), 08 (Leave a Lab and come back), 14 (Linked Lab files and Interview Questions on the Review list), 19 (Docker Track Interview Questions)

**Status:** ready-for-human

- [x] `docker compose up` works on a clean WSL setup by following the README alone; any gap found is fixed in the README
- [x] The app reports all 9 Labs verified and all 9 Interview Questions passing the structural check
- [ ] The Learner has passed every Beginner Lab and answered at least one Interview Question at each Level
- [ ] Bugs found are filed as new tickets in this folder

## Comments

**2026-12-13, Claude:** Agent part of the run, on the existing WSL setup (not a clean one).
- Rebuilt with the README's `docker compose up -d --build`. `/api/health` is ok.
- `/api/labs` lists all 9 Labs, so all 9 are verified (unverified Labs are hidden). The startup log has no "Interview Question hidden" lines, and `/api/tracks/docker` shows 3 Interview Questions per Level.
- Still the Learner's: the clean-WSL README run, passing the 3 Beginner Labs (none passed yet), and answering one Interview Question per Level (none answered yet). No bugs found so far.

**2026-12-13, Claude:** Clean WSL run done in a throwaway Ubuntu 24.04 distro (`dip-clean`, since unregistered), with the main distro's Docker and Sysbox stopped meanwhile because WSL distros share one network. Following the README, `docker compose up -d --build` came up: health ok, 9 Labs listed, 3 Interview Questions per Level, and a `docker-first-dockerfile` Attempt started under Sysbox and ran its Check. Three README gaps were found and fixed:
- No step said where the project goes: added "put it in your WSL home, not under `/mnt/c`, and `cd` into it".
- The Sysbox file is `sysbox-ce_0.7.2.linux_amd64.deb` (no `-0`): the README now gives the exact `curl` URL and install command.
- With Docker Desktop installed on Windows, `docker compose version` passes before Docker Engine is installed (Docker Desktop's `docker` is on the WSL `PATH`): the check now also asks for `command -v docker` to print `/usr/bin/docker`.
- Not tested: `.wslconfig` (one file for all distros, already set) and step 1's `wsl --shutdown`. Not a README gap: the first install failed because C: was full; reinstalling with `--location` on D: worked.
