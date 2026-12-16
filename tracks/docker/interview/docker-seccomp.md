---
id: docker-seccomp
track: docker
level: senior
title: "A service fails with \"Operation not permitted\" and only works with seccomp unconfined. How do you fix it properly?"
---
After a base-image upgrade, a service dies with "Operation not permitted" on startup. It works with `--security-opt seccomp=unconfined`, and security will not accept that. How do you find the cause and fix it properly?

## Key points
- Docker's default seccomp profile is an allowlist: syscalls not on it fail with an error, typically `EPERM`.
- It blocks about 44 of 300+ syscalls, such as `keyctl`, `mount`, `unshare` and namespace-creating `clone`; many also need `CAP_SYS_ADMIN`.
- Find the blocked syscall: `strace -f` in a test run, or a profile with `SCMP_ACT_LOG` so blocked calls appear in the audit log.
- Start from Docker's default profile, allow only the extra syscall, and pass it with `--security-opt seccomp=/path/profile.json`.
- Rule out AppArmor: `docker-default` applies unless overridden, and denials show in `dmesg` as `apparmor="DENIED"`.
- In Kubernetes, use `seccompProfile.type: Localhost` for the custom profile, or `RuntimeDefault`.

## Model answer
The fact that `seccomp=unconfined` fixes it tells me a syscall is being blocked. Docker's default seccomp profile is an allowlist: about 44 of the 300 or more syscalls are not allowed, and calling one fails with an error such as `EPERM`, which the app reports as "Operation not permitted". A base-image upgrade often brings a newer libc or runtime that uses a syscall the old one did not. A well-known case was glibc starting to use `clone3`, which older Docker versions' profiles rejected with `EPERM` instead of `ENOSYS`, so glibc did not fall back to `clone`. The proper fix there was upgrading Docker, which updates the profile.

So first I find which syscall. On a test host I run the container with `strace -f` on the entrypoint, or run it with a profile whose default action is `SCMP_ACT_LOG`, so blocked calls are logged to the audit log instead of failing. Either way I get the syscall name. I also rule out AppArmor, because it gives similar errors: `dmesg` shows `apparmor="DENIED"` lines naming the `docker-default` profile if that is the cause. And I check whether the fix is a newer Docker or containerd, because the shipped default profile is updated as new syscalls become safe.

If the app genuinely needs that syscall, I take Docker's default profile JSON, add only that syscall to the allow list, and run with `--security-opt seccomp=/etc/docker/seccomp/app.json`. The CLI reads that file on the client side. I keep the profile in version control and review it with security, which is a much easier conversation than "turn it off". In Kubernetes, the profile goes on each node and Pods use `seccompProfile: { type: Localhost, localhostProfile: ... }`. I also check the host kernel has seccomp enabled at all, because without it the container runs with no filtering.

## Follow-ups
### How do you find the minimal set of syscalls a new service needs without breaking it in production?
Record them in a test environment that runs real traffic: run with a logging profile or a tool that traces syscalls, collect the set over a full test cycle, and build an allowlist from it. Then run it in log mode in staging before enforcing.

### Why is `RuntimeDefault` worth setting in Kubernetes when Docker applies a profile by default?
Kubernetes historically ran containers unconfined unless a profile was set, so `RuntimeDefault` makes the runtime's default profile explicit. The restricted Pod Security Standard requires it.

## Sources
- Asked in: https://adhdecode.com/interviews/docker/docker-security-capabilities-and-seccomp/
- https://docs.docker.com/engine/security/seccomp/
- https://docs.docker.com/engine/security/apparmor/
- https://kubernetes.io/docs/tasks/configure-pod-container/security-context/
- Unverified: the glibc `clone3` example and the `SCMP_ACT_LOG` approach were not checked against a primary source in the research.
