# Make rebuilds fast

`/lab` holds the Example App in `/lab/app` and a `Dockerfile` that builds it. It works, but every edit to `app.py` reinstalls every Python package. The build context also carries the repo's `.git` folder and Python's `__pycache__` folders, which the image has no use for.

Change the `Dockerfile` and `.dockerignore` so that:

- `docker build` still succeeds in `/lab`, and the container answers `GET /health` on port 8000
- after an edit to `app/app.py` alone, the `pip install` step comes **from the cache**
- the build context leaves out `.git` and every `__pycache__` folder

Try it in the terminal: `docker build -t lab .`, change a line in `app/app.py`, and build again. BuildKit prints `CACHED` next to each step it reused. Then press **Check**.
