# Turn the CI job into a reusable workflow with inputs

`/lab` is the Example App's repo. `.github/workflows/ci.yml` runs one `test` job: check out, set up Python 3.12, a quick syntax check of `app/` (`python -m compileall -q app`), then the unit tests. Other repos want the same job without copying it.

Move the job into a reusable workflow, `.github/workflows/python-ci.yml`, that other workflows call:

- it starts on `workflow_call`, with two inputs: `python-version` (a string, required) and `run-lint` (a boolean, default `true`)
- it sets up the Python version it is given, and runs the syntax check only when `run-lint` is true
- `ci.yml` keeps its triggers and calls `python-ci.yml` with `python-version: "3.12"`, instead of running the steps itself

Nothing here runs on GitHub: the check reads your workflows and never runs them. It passes when:

- actionlint reports no problems, including the checks of `ci.yml`'s call against `python-ci.yml`'s inputs
- `python-ci.yml` declares `python-version` (string, required) and `run-lint` (boolean, default `true`)
- `python-ci.yml` uses both inputs
- a job in `ci.yml` has `uses: ./.github/workflows/python-ci.yml`, passes `python-version`, and has no `runs-on` or `steps`
- the unit tests run in `python-ci.yml` and no longer in `ci.yml`

Try it in the terminal:

```sh
python3 -m unittest discover -s app   # the tests the workflow runs
actionlint                            # lints both workflows, and the call between them
```

Then press **Check**.
