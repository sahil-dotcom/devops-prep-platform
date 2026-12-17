---
id: cicd-skipped-required-check
track: cicd
level: intermediate
title: Path filters made a required check hang on "Pending" and PRs cannot merge
---
The backend tests workflow has `paths: ['backend/**']` and its `test` check is required on `main`. A pull request that only changes the docs now shows the check as "Expected - Waiting for status to be reported" forever and cannot merge. Why, and how do you fix it without dropping the requirement?

## Key points
- A workflow skipped by path or branch filters leaves its required checks Pending; GitHub advises not to require workflows that can be skipped.
- A job skipped by its `if:` reports Success.
- Pattern: run the workflow always, detect changes in a first job, skip jobs with `if:`, and require a single final gate job.
- The gate needs `if: always()` (or `!cancelled()`) and must fail when any `needs.<job>.result` is `failure` or `cancelled`; values are `success`, `failure`, `cancelled`, `skipped`.
- Merge queues need the `merge_group` trigger, or required checks never report.

## Model answer
When a path filter skips a whole workflow, the workflow never starts, so its checks are never reported. Branch protection is waiting for a check named `test` that will not arrive, and it stays Pending. GitHub's own advice is not to make a workflow required if it can be skipped by path or branch filters.

The difference that saves us: a job skipped by its own `if:` condition does report, and it reports Success. So I move the decision from the trigger into the jobs. The workflow runs on every pull request. A first `changes` job detects whether `backend/**` changed (with `dorny/paths-filter` or a `git diff`) and exposes an output. The `test` job has `needs: changes` and `if: needs.changes.outputs.backend == 'true'`.

Then I require a single gate job instead of the individual jobs:

```yaml
gate:
  needs: [changes, test]
  if: ${{ !cancelled() }}
  runs-on: ubuntu-latest
  steps:
    - run: exit 1
      if: ${{ contains(needs.*.result, 'failure') || contains(needs.*.result, 'cancelled') }}
```

Each `needs.<job>.result` is `success`, `failure`, `cancelled` or `skipped`. The gate passes when tests passed or were skipped, and fails when anything failed or was cancelled. Requiring one gate also means adding a job later does not need a branch protection change.

If the repo uses a merge queue, the workflow also needs `on: merge_group`; otherwise required checks are never reported for the queued merge and it never lands.

## Follow-ups
### Why must the gate not just be `needs: [a, b]` without `if: always()`?
If a dependency fails, the gate is skipped, and a skipped job reports Success, so a failing PR could merge. The gate must always run and check the results itself.

## Sources
- Asked as a GitHub feature request (community discussion 44490), not on an interview page: https://github.com/orgs/community/discussions/44490
- https://docs.github.com/en/enterprise-cloud@latest/pull-requests/how-tos/merge-and-close-pull-requests/troubleshooting-required-status-checks#handling-skipped-but-required-checks
- https://github.com/dorny/paths-filter
- https://docs.github.com/en/actions/reference/workflows-and-actions/expressions#status-check-functions
- https://docs.github.com/en/actions/reference/workflows-and-actions/contexts#needs-context
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idneeds
