---
id: cicd-pr-pipeline
track: cicd
level: beginner
title: Walk me through the CI a pull request goes through before it can merge
fromLab: cicd-first-workflow
file: .github/workflows/ci.yml
---
Here is the first CI workflow you wrote for the Example App. A developer opens a pull request against `main`. Walk me through what happens, from the moment the PR is opened to the moment it can be merged.

## Key points
- `on: pull_request` runs by default for the `opened`, `synchronize` and `reopened` activity types.
- For an open, mergeable PR the run tests the merge commit: `GITHUB_REF` is `refs/pull/<n>/merge`.
- Jobs (lint, unit test, build) run in parallel by default; `needs` orders the ones that depend on others.
- Branch protection or a ruleset with "Require status checks to pass before merging" blocks the merge until the checks pass.
- PRs from forks get a read-only `GITHUB_TOKEN` and no secrets.
- Set `timeout-minutes` per job; the default is 360 minutes.

## Model answer
The workflow has `on: pull_request` with no filter, so it starts when the PR is opened, every time a new commit is pushed to it (`synchronize`), and when it is reopened. Those three are the default activity types; anything else, like `labeled`, needs `types:`. It also has `push: branches: [main]`, so the same tests run again on the commit that actually lands.

For an open PR that can merge, GitHub does not test the branch head on its own. It builds a merge commit of the branch into `main` and checks out `refs/pull/<n>/merge`, so the run answers "does this still work once it is on top of today's `main`?".

The `test` job runs on a fresh `ubuntu-latest` runner with an empty workspace. `actions/checkout@v4` fetches the code, `actions/setup-python@v5` installs Python 3.12, and `python -m unittest discover -s app` runs the tests. A failing test exits non-zero, which fails the step, the job and the check. I set `timeout-minutes: 10` because the default is 360: a hung test would otherwise hold a runner for six hours. If I added lint or build jobs they would run in parallel with `test`; I would only use `needs` where one job really depends on another's result.

The workflow on its own blocks nothing. What stops the merge is a branch protection rule or ruleset on `main` with "Require status checks to pass before merging" naming the `test` check. Until it is green, the merge button stays disabled.

One caveat: if the PR comes from a fork, the run gets a read-only `GITHUB_TOKEN` and no secrets, so CI on PRs must not depend on credentials.

## Follow-ups
### Why test the merge commit and not just the branch head?
It shows whether the change still works on top of the current base branch, which is what will actually land. A branch that is green on its own can break once combined with what merged to `main` since it was cut.

### The PR's check passed yesterday, `main` has moved on, and now `main` is red after the merge. How?
The merge commit was tested against yesterday's `main`. Requiring branches to be up to date before merging, or a merge queue, retests against the latest base.

## Sources
- Asked in: https://github.com/bregman-arie/devops-exercises/blob/master/topics/cicd/README.md
- https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#pull_request
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobs
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idneeds
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idtimeout-minutes
- https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/available-rules-for-rulesets#require-status-checks-to-pass-before-merging
