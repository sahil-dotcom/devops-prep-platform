# Write the first CI workflow

`/lab` is the Example App's repo, with no CI yet. `app/` holds a small HTTP service on the Python standard library (`app.py`, with a `/health` handler) and its unit tests (`test_app.py`).

Write `.github/workflows/ci.yml` so that GitHub Actions runs the unit tests:

- on every pull request, and on every push to `main`
- on `ubuntu-latest`, with the code checked out first
- with the command `python -m unittest discover -s app`
- stopping a hung run after 10 minutes (GitHub's default is 6 hours)

Nothing here runs on GitHub: the check reads your workflow and never runs it. It passes when:

- actionlint reports no problems
- the workflow runs on `pull_request` and on pushes to `main`
- every job checks out the code first
- a step runs the unit tests
- every job has a `timeout-minutes` of at most 30

Try it in the terminal:

```sh
python3 -m unittest discover -s app   # the command your workflow runs
actionlint                            # lints every workflow in .github/workflows
```

Then press **Check**.
