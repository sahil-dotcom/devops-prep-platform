# Cancel stale runs and cache dependencies

`/lab` is the Example App's repo (`app/`), with a CI workflow in `.github/workflows/ci.yml` that runs on pull requests and on pushes to `main`. It installs `app/requirements.txt` with `pip` and runs the unit tests.

Two complaints from the team:

- every push to a pull request starts a new run while the old one keeps going, so runners are busy testing commits nobody cares about any more
- every run downloads all dependencies from scratch

Make the workflow cancel superseded runs on pull requests, but never a run on `main`, where every merge must be tested. Cache pip's downloads, keyed on `app/requirements.txt`, so a change to the requirements starts a fresh cache; on a miss, fall back to the newest older cache.

Nothing here runs on GitHub: the check reads your workflow and never runs it. It passes when:

- actionlint reports no problems
- a concurrency group includes `github.workflow` and the ref, with a fallback (`||`)
- `cancel-in-progress` is an expression that cancels only for pull requests
- an `actions/cache` key includes `runner.os` and `hashFiles` of `requirements.txt`, or `actions/setup-python` has `cache: pip`
- with `actions/cache`, a `restore-keys` line is the key up to the hash

Run `actionlint` in the terminal to lint the workflow, then press **Check**.
