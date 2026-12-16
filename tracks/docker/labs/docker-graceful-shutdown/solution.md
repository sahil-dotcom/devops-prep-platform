`CMD gunicorn work:app` is the shell form, so Docker runs `/bin/sh -c "gunicorn work:app"`. The image's `sh` is dash, which does not replace itself with its last command, so **PID 1 is the shell** and gunicorn is its child.

`docker stop` sends `SIGTERM` to PID 1 and nothing else. The kernel gives PID 1 no default signal actions: a signal it has no handler for is ignored, and `sh` installs none. Nothing happens for 10 seconds, then Docker sends `SIGKILL`, which kills everything at once, including requests in flight. Exit code 137 (128 + 9) is the trace.

With the exec form, `CMD ["gunicorn", "work:app"]`, gunicorn is PID 1. On `SIGTERM` it stops accepting connections, waits up to its graceful timeout (30 s by default) for the requests in flight to finish, and exits 0. The stop takes as long as the slowest request, about 1.5 s here.

`docker run --init` alone does not fix it. tini becomes PID 1 and forwards `SIGTERM` to its child, the shell. The shell is no longer PID 1, so `SIGTERM` kills it at once, and gunicorn dies with the container: fast, but the request is lost. `--init` helps when PID 1 is your app and it does not reap zombies. It does not make a shell pass signals on. Inside a shell form, `exec gunicorn work:app` would also work.
