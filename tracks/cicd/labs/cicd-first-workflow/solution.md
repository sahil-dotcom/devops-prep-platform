`on:` lists two events. `pull_request:` with no filter runs for every pull request into any branch. `push:` with `branches: [main]` runs only for pushes to `main`, which includes merging a pull request. Together they test a change before it merges and again on the merged result.

The runner starts with an empty workspace, so `actions/checkout` comes first: without it there is no `app/` to test. `actions/setup-python` pins the Python version instead of relying on whatever the runner image ships. The test step is a plain `run:` with the same command you can run in the terminal, so CI and your machine test the same way.

`timeout-minutes: 10` goes on the job. Without it a hung test holds a runner for GitHub's default of 6 hours. Pin `actions/checkout@v4` to a commit SHA in real repos; a later Lab covers that.
