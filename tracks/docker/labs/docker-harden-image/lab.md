# Harden the 2 GB image

`/lab/Dockerfile` builds the Example App (in `/lab/app`) on `python:3.12`. It works, but a security review turned it down:

- the image is **over 1 GB** (`docker images` shows about 1.7 GB)
- it runs as **root**
- the company's private package index token, in `/lab/index-token.txt`, is **baked into the image**. `install-private.sh` needs it as `$INDEX_TOKEN` to install `private_pkg` (there is no real index: the script only checks that a token was given).

Change the `Dockerfile` so that:

- the image is **under 200 MB**
- the app runs as a **non-root user**
- the token reaches the build only as a **BuildKit secret** with the id `index_token`, and is in **no layer and no history entry**
- the app still works: `GET /health` answers on port 8000, and `private_pkg` is installed

The check builds the image twice: once as below, once without the `--build-arg`. Build it the same way:

```sh
docker build --secret id=index_token,src=index-token.txt --build-arg INDEX_TOKEN="$(cat index-token.txt)" -t lab .
docker history --no-trunc lab
```

The check counts the image's uncompressed layers, the classic image size. This engine's image store shows more in `docker images`, because it also counts the compressed copy of each layer (`docker image ls --tree` shows both). Base images available offline: `python:3.12` and `python:3.12-slim`. Then press **Check**.
