# Fix the triggers that never fire

`/lab` is the Example App's repo. `app/` holds the service and its unit tests, `docs/` its documentation, and `.github/workflows/ci.yml` its CI. The workflow is meant to run:

- for pull requests and for pushes to `main`, when they change a file anywhere under `app/` (subfolders too) or the workflow file itself
- never for a change that touches only `docs/`
- once a week on a schedule, so a change in the runner image shows up even in a quiet week

Today GitHub refuses to run it at all, and once it runs it would run far too often. Fix the `on:` section.

The check reads your workflow and never runs it. It passes when:

- actionlint reports no problems
- no event uses both `branches` and `branches-ignore`, or both `paths` and `paths-ignore`
- `app/app.py`, `app/sub/x.py` and `.github/workflows/ci.yml` each start CI for a push to `main` and for a pull request into `main`, by GitHub's filter rules
- a change to `docs/readme.md` alone starts neither
- there is exactly one schedule, and it runs once a week

Try `actionlint` in the terminal, then press **Check**.
