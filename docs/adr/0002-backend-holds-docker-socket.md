# The backend container holds the host Docker socket

The `app` service mounts `/var/run/docker.sock` and uses dockerode to create, exec into and remove the per-Attempt Sysbox sandboxes on `labnet`. No other container gets the socket, and sandboxes never do (see ADR 0001). Its ports are published on `127.0.0.1` only.

The socket makes the backend root-equivalent on the WSL host. We accept that because the backend is trusted code written for one Learner on their own machine, and the Learner's commands only ever run inside sandboxes. The alternatives were weaker or broke a constraint. A socket proxy must still allow container create, with a chosen runtime and mounts, so it adds a moving part without removing the escalation path. Running the backend on the host outside Compose would break "one `docker compose up`".

## Consequences

- A bug in the backend's sandbox code (for example a mount built from Lab content) could reach the host. Sandbox create options are fixed in code, never taken from `lab.yaml`.
- Exposing the app beyond localhost would turn this into a remote root hole. Multi-user hosting stays out of scope unless this ADR is revisited.
- The backend labels every sandbox it creates and removes labelled leftovers at startup.
