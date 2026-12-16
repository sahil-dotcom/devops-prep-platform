---
id: docker-restart-policies
track: docker
level: beginner
title: "After a reboot, only half the containers came back. Why?"
---
After a kernel-patch reboot, half the containers on a host came back and half did not. Nobody changed anything. Why, and how do you make the host come back predictably?

## Key points
- There are four restart policies: `no` (the default), `on-failure[:max-retries]`, `always` and `unless-stopped`.
- Containers started without a policy, as `no`, are not started again when the daemon starts.
- On daemon start, `always` restarts a container even if it was stopped by hand, and `unless-stopped` leaves a manually stopped one stopped.
- `on-failure` reacts to the process exiting with an error, not to the daemon restarting.
- A policy takes effect only once a container has run for 10 seconds, which stops a broken container from looping.
- Restarts back off: the delay starts at 100 ms and doubles each time, up to one minute.

## Model answer
Whether a container comes back after a reboot depends only on its restart policy, and different people start containers in different ways. The default policy is `no`, so anything started with a plain `docker run` stays down after the daemon restarts. That alone often explains "half came back": the ones started from a Compose file with `restart: unless-stopped` returned, and the ones someone started by hand did not.

The other policies behave differently at daemon start. `always` brings the container back even if someone had stopped it on purpose. `unless-stopped` brings it back unless it was stopped by hand before the reboot, so a container an engineer stopped last week stays stopped, which looks like a failure but is the policy working. `on-failure` is about the process exiting with a non-zero code, and it does not restart the container just because the daemon restarted.

To check, I run `docker inspect --format '{{.Name}} {{.HostConfig.RestartPolicy.Name}} {{.State.Status}}' $(docker ps -aq)` and compare the policy with what came back. Containers that came back and then died need their logs, because a dependency such as a database or a mounted disk may not have been ready yet; the restart backoff, starting at 100 ms and doubling to a minute, keeps retrying them.

The fix is to make it declarative: every long-running service gets an explicit policy, usually `unless-stopped`, from a Compose file or a systemd unit kept in version control, not from someone's shell history. `docker update --restart unless-stopped <name>` fixes existing containers without recreating them.

## Follow-ups
### How does this map to Kubernetes `restartPolicy`, and what is CrashLoopBackOff?
A Pod's `restartPolicy` is `Always`, `OnFailure` or `Never`, and Deployments require `Always`. The kubelet restarts failing containers with an exponential backoff capped at five minutes, and CrashLoopBackOff is the status shown while it waits between restarts.

### Why does Docker wait 10 seconds before a restart policy counts?
So that a container that crashes straight away does not restart in a tight loop and flood the daemon. A container must stay up 10 seconds for the backoff to reset.

## Sources
- Asked in: https://www.dataquest.io/blog/docker-interview-questions-and-answers ; https://github.com/bregman-arie/devops-exercises/blob/master/topics/containers/README.md ; https://linuxhandbook.com/docker-interview-questions/
- https://docs.docker.com/engine/containers/start-containers-automatically/
- https://github.com/moby/moby/blob/master/daemon/internal/restartmanager/restartmanager.go
- https://kubernetes.io/docs/concepts/workloads/pods/pod-lifecycle/
