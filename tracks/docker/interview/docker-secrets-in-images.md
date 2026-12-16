---
id: docker-secrets-in-images
track: docker
level: senior
title: How do you keep secrets out of images, and how would you prove an image is clean?
fromLab: docker-harden-image
file: Dockerfile
---
Here is your hardened Dockerfile. The build needs a private index token. How do you keep secrets like that out of images, and how would you prove an image you are handed is clean?

## Key points
- Layers are additive: a file deleted in a later step is still in the earlier layer and can be extracted.
- `ARG` and `ENV` values are recorded in the image config and history (`docker history --no-trunc`).
- A BuildKit secret mount (`RUN --mount=type=secret`) exposes the secret to one step and never writes it to a layer.
- `COPY` only what the image needs, and keep secrets out of the build context with `.dockerignore`.
- Runtime secrets come from the environment or a secret store at run time, never baked in.
- Prove it: inspect history and config, then `docker save` and search every layer, or use a secret scanner.
- If a secret was ever in a pushed image, assume it leaked and rotate it.

## Model answer
The starting image leaked the token twice, in the two classic ways. `ARG INDEX_TOKEN` put its value into the history entry of every later `RUN`, visible to anyone with `docker history --no-trunc`. And `COPY . .` copied `index-token.txt` into a layer. Deleting it later would not have helped: an image is a stack of additive layers, and a deletion is just a new layer hiding the file, which is still there to extract from the earlier one.

The fix is a BuildKit secret mount. The secret is passed to the build with `--secret id=index_token,src=...` and used in one step: `RUN --mount=type=secret,id=index_token,env=INDEX_TOKEN sh install-private.sh`. During that step it exists only in a tmpfs mount or the step's environment; it is never written to a layer, and the history shows only the instruction. The same applies to SSH keys with `--mount=type=ssh`. I also copy only the files I need, instead of `COPY . .`, and keep credentials out of the context with `.dockerignore`. Secrets the app needs at run time are not baked in at all: they come from the orchestrator's secrets or a secret manager when the container starts.

To prove an image is clean, I check the metadata and then every byte. `docker history --no-trunc` and `docker inspect` show build arguments and environment variables. Then I `docker save` the image and search each layer tarball and the config for the secret or for secret-shaped strings, which is what the Lab's check does; scanners such as TruffleHog or Trivy's secret scanner do this at scale in CI. And if a secret was ever in an image that was pushed, I rotate it: anyone who pulled it has it.

## Follow-ups
### Why not just pass the token with `--build-arg` and unset it afterwards?
The value is stored in the image's history for every `RUN` that used it. Build arguments are meant for non-secret parameters such as versions.

### Does squashing the image fix a leaked layer?
It hides the file in the final image, but the history and any copy pushed before squashing still have it, and it costs layer sharing. Fix the Dockerfile and rotate the secret instead.

### What about multi-stage: is a secret in the build stage safe?
The final image does not contain the build stage's layers, but the build cache and any pushed intermediate or cache images do. Use a secret mount even in build stages.

### How should the running container get its database password?
At run time from the platform: Kubernetes Secrets, ECS task secrets, or a secret manager, delivered as a file or environment variable. Files are slightly safer, since environment variables show up in `docker inspect` and crash dumps.
