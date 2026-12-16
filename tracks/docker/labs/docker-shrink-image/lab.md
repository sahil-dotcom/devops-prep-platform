# Shrink the image below 30 MB

`/lab` holds a tiny Go program and a Dockerfile that builds it. The image works, but it ships the whole Go toolchain: it is several hundred MB for a program that prints one line.

Change the `Dockerfile` so that:

- `docker build` still succeeds in `/lab`
- the image is **under 30 MB**
- running it still prints `hello from the lab`

Base images available offline: `golang:1.23-alpine`, `alpine:3.20`, and `scratch`.

Try it in the terminal with `docker build -t lab .`, `docker images lab` and `docker run --rm lab`, then press **Check**.
