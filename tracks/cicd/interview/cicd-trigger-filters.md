---
id: cicd-trigger-filters
track: cicd
level: beginner
title: The workflow runs on every push. Make it run only for the backend on main and release branches
fromLab: cicd-fix-triggers
file: .github/workflows/ci.yml
---
Here is the CI workflow whose triggers you fixed. It used to run on every push to every branch, docs changes included. How do you make it run only when the backend changes, and only on `main` and release branches?

## Key points
- Use `branches` and `paths` under `push` or `pull_request`; one event cannot combine `branches` with `branches-ignore`, or `paths` with `paths-ignore`.
- With both `branches` and `paths` set, the workflow runs only if both match.
- Negative `!` patterns are order-sensitive: a later pattern overrides an earlier one.
- Path filters are not evaluated for tag pushes.
- For other PR activity (for example `labeled`) add `types:`.

## Model answer
I filter on the event, not inside the jobs, so nothing starts at all for changes that do not matter. Under `push` I set `branches: [main, 'release/**']` and `paths: ['app/**', '.github/workflows/ci.yml']`. With both filters, a push must match both: a docs change to `main` does not run it, and a backend change on a feature branch does not either. I give `pull_request` the same `paths`, so PRs that touch the backend are tested and docs-only PRs are not.

The pattern rules matter. `*` stops at a slash, so `app/*` matches `app/app.py` but not `app/sub/x.py`; `app/**` matches everything under `app/`. I include the workflow file itself, so a change to CI is tested by CI.

Two mistakes broke the original workflow and actionlint flags both: an event cannot have both `branches` and `branches-ignore`, or both `paths` and `paths-ignore`. To include and exclude in one list, I use `paths` with a later `!` pattern, for example `'app/**'` then `'!app/docs/**'`; order matters, because the last matching pattern wins.

Two more things to know: path filters are ignored for tag pushes, and `pull_request` only runs for `opened`, `synchronize` and `reopened` unless I list more under `types:`. The scheduled run in this Lab uses `cron: '17 3 * * 1'`, Mondays at 03:17 UTC; cron schedules always run on the default branch.

## Follow-ups
### A required check from this workflow now sits on "Pending" for docs-only PRs. Why?
A workflow skipped by path filtering never reports its checks, so a required check from it stays pending and blocks the merge.

### Why `'release/**'` and not `'release/*'`?
`*` does not match `/`, so `release/*` misses `release/2026/q1`. `**` matches any depth.

## Sources
- Asked in: https://alexyorke.github.io/beginning-ci-cd-book/chapters/common_github_actions_questions.html
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#onpull_requestpull_request_targetbranchesbranches-ignore
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#onpushpull_requestpull_request_targetpathspaths-ignore
- https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#pull_request
- https://docs.github.com/en/enterprise-cloud@latest/pull-requests/how-tos/merge-and-close-pull-requests/troubleshooting-required-status-checks#handling-skipped-but-required-checks
