---
id: docker-layer-order
track: docker
level: intermediate
title: Why does order matter in your Dockerfile?
fromLab: docker-layer-caching
file: Dockerfile
---
Here is your Dockerfile from the layer-caching Lab. Walk me through why it is ordered this way.

## Key points
- Each instruction produces a layer, and Docker reuses a cached layer when the instruction and its inputs are unchanged.
- A cache miss rebuilds that layer and every layer after it.
- For `COPY`, the cache key is a checksum of the copied files' contents.
- Put what changes least first: base image, system packages, dependency manifests, dependency install, then the app code.
- Copying only `requirements.txt` before `pip install` means a code edit reuses the install layer.
- `.dockerignore` keeps `.git`, `__pycache__` and other noise out of the build context so they cannot invalidate the cache.
- A `RUN` is cached by its command text, not by what it downloads, so pin versions or bust the cache deliberately.

## Model answer
Every instruction creates a layer, and BuildKit keeps a cache of them. For each step it checks whether it has already built that exact instruction on top of that exact parent layer; for `COPY` and `ADD` it also checks a checksum of the files being copied. On a hit it reuses the layer instantly. On a miss it rebuilds that step, and every step after it, because each layer sits on the one before it.

So I order from least to most frequently changed. The base image and `WORKDIR` come first. Then I copy only `requirements.txt` and the wheels and run `pip install`: that is the slow step, and its input only changes when dependencies change. `app.py` is copied after that. When I edit the code, only the final `COPY` and the cheap steps after it rebuild, and the install comes straight from cache. If I copied the whole app before installing, any one-character edit would invalidate the copy and force a full reinstall.

The other half is `.dockerignore`. The build context is everything sent to the builder, and a `COPY` of a directory hashes all of it. Without `.dockerignore`, changes in `.git`, `__pycache__` or local virtualenvs change that checksum and bust the cache for no reason, and they also make the context slow to send and can leak into the image.

## Follow-ups
### Your `RUN apt-get update && apt-get install` never picks up new packages. Why?
The `RUN` is cached on its command text, which has not changed, so the old layer is reused. Pin package versions and change them on purpose, rebuild with `--no-cache` or `--pull` on a schedule, and always keep `update` and `install` in one `RUN`.

### How do you share the build cache in CI, where every runner starts empty?
Export and import it: `docker buildx build --cache-to type=registry,ref=... --cache-from type=registry,ref=...`, or the CI system's own cache backend (`type=gha` on GitHub Actions).

### What does `RUN --mount=type=cache` add?
A persistent cache directory for a single step, such as pip's or apt's download cache, that survives between builds and is never written into the image. Even when the layer has to be rebuilt, the downloads are reused.

### Does combining commands into one `RUN` still matter?
For size, yes, when a later step would delete files an earlier one created: deleting in a later layer does not shrink the earlier one. For the cache, fewer bigger layers mean a change rebuilds more, so group by how often things change.
