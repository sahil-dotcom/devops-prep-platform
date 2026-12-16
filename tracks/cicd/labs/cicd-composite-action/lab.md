# Extract a composite action

`/lab` is the Example App's repo (`app/`). Its CI workflow, `.github/workflows/ci.yml`, has three jobs, `test`, `compile` and `smoke`, and all three repeat the same setup after checkout: install Python 3.12, upgrade pip, install `app/requirements.txt`. A change to the setup has to be made three times, and sooner or later one copy is forgotten.

Move the setup into a composite action in `.github/actions/setup-app/action.yml`, with an optional `python-version` input that defaults to `3.12`, and call it from all three jobs.

Nothing here runs on GitHub: the check reads your files and never runs them. It passes when:

- actionlint reports no problems (it also checks the action's metadata and inputs where the workflow calls it)
- `action.yml` has a `name`, a `description` and `runs.using: composite`
- every `run:` step of the action sets `shell`
- the action has an optional `python-version` input defaulting to `3.12`, and its steps use it
- `test`, `compile` and `smoke` each call `./.github/actions/setup-app` after `actions/checkout`, and none of them still runs setup-python or `pip install` itself

Run `actionlint` in the terminal to lint the workflow, then press **Check**.
