Three problems, and actionlint finds all of them:

1. **`branches` with `branches-ignore` on `push`.** An event takes one or the other. `branches: [main]` already leaves out every other branch, so `branches-ignore` goes.
2. **`paths` with `paths-ignore` on `pull_request`.** Same rule. Keep `paths`: a list of what should start CI is easier to get right than a list of what should not. To exclude inside it, add a later `!` pattern, such as `'!app/**/*.md'`: in a filter list the last pattern that matches decides.
3. **`cron: '*/2 * * * *'`** asks for a run every two minutes, below GitHub's floor of five. `'17 3 * * 1'` runs on Mondays at 03:17 UTC. An odd minute avoids the load at the top of the hour, when scheduled runs are most often delayed.

Then the filters themselves. In GitHub's patterns `*` does not match `/`, so `app/*` misses `app/sub/x.py`; `app/**` matches every file under `app/`. `push` had no path filter at all, so a docs-only commit to `main` ran CI. Both events now list `app/**` and the workflow file, so a change to CI is tested by CI. Path filters do not apply to `schedule`.

A required status check on a workflow that path filters skip stays "Pending" and blocks the merge. Make such checks required only on workflows that always run, or add a job that always reports.
