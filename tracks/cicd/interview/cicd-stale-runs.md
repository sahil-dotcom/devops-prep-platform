---
id: cicd-stale-runs
track: cicd
level: intermediate
title: Five pushes to a PR start five runs, and two staging deploys collided
fromLab: cicd-speed-up-ci
file: .github/workflows/ci.yml
---
Here is the workflow where you added `concurrency`. Before that, five quick pushes to a pull request started five full runs, and two staging deploys from `main` ran at the same time and overwrote each other. Explain how your `concurrency` block fixes both, and what you would change for a deploy job.

## Key points
- A concurrency group allows one running and one pending run; a newer pending run replaces the older pending one.
- `cancel-in-progress: true` also cancels the running one; group on `${{ github.workflow }}-${{ github.ref }}` for CI.
- `github.head_ref` exists only for PR events; fall back to `github.run_id`.
- Group names are case-insensitive.
- Workflow-level `concurrency` may only use `github`, `inputs`, `vars`; job-level also `needs`, `strategy`, `matrix`.
- `queue: max` holds up to 100 pending runs and cannot be combined with `cancel-in-progress: true`.

## Model answer
A concurrency group lets at most one run be in progress and one be pending. When a third run joins the group, it replaces the pending one, which is cancelled. Group names are compared case-insensitively.

In my workflow the group is `${{ github.workflow }}-${{ github.head_ref || github.ref }}`. On a pull request `github.head_ref` is the PR's branch, so every push to that PR lands in the same group; on a push it is empty, so the group falls back to the ref, one group per branch. (If you need a group that never collides, `github.run_id` is the unique fallback.) Workflow-level `concurrency` can only use the `github`, `inputs` and `vars` contexts, which is enough here.

`cancel-in-progress: ${{ github.event_name == 'pull_request' }}` goes further for PRs: the new run also cancels the one already running. So five quick pushes end with one run testing the latest commit. On `main` it is false, so runs queue instead of being cut off halfway.

The colliding staging deploys are the same group idea applied to the deploy job: a job-level `concurrency: staging-deploy` with no `cancel-in-progress`. Only one deploy runs at a time; the next waits, and a newer one replaces an older waiting one, so you never deploy something already superseded. Job-level `concurrency` can also use `needs`, `strategy` and `matrix`. If every queued deploy must run in order, `queue: max` keeps up to 100 pending runs instead of one, but it cannot be combined with `cancel-in-progress: true`.

## Follow-ups
### `cancel-in-progress` killed a production deploy halfway. How do you avoid that?
Use a job-level group for the deploy job without `cancel-in-progress` (or with `queue: max`), and keep cancellation on the build and test jobs only. A deploy should finish or never start.

## Sources
- Asked in: https://adhdecode.com/interviews/github-actions/concurrency-groups-queue-management/
- https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/control-workflow-concurrency
- https://docs.github.com/en/actions/reference/workflows-and-actions/contexts#context-availability
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#concurrency
- https://docs.github.com/en/actions/reference/limits
