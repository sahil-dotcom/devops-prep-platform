# Fix the workers that keep getting killed

`/lab/compose.yaml` runs the Example App (in `/lab/app`) with `wsgi.py`, which gives every gunicorn worker a 16 MB lookup cache when it boots. It moved from a VM to a container with a **128 MB memory limit**, and since then requests fail at random, even though `docker compose ps` shows the container up.

Find out why, and change `compose.yaml` so that:

- the memory limit **stays at 128 MB**, or is raised with a reason in a comment just above `mem_limit`
- no worker is **OOM-killed** during a short burst of load
- every request in the burst gets an answer

Useful commands: `docker compose logs app`, `docker stats lab-app-1`, `docker inspect lab-app-1`, and `docker compose up -d` after each edit.

Then press **Check**. The check recreates the container itself and sends 40 requests at once.
