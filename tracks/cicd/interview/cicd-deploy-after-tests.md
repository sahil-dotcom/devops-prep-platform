---
id: cicd-deploy-after-tests
track: cicd
level: beginner
title: Deploy must only run after tests pass, and the team must hear about failures
---
Your workflow has a `test` job and a `deploy` job, and they run at the same time. Make `deploy` run only after the tests pass, and make sure the team is notified when anything fails.

## Key points
- Jobs run in parallel unless `needs` is set.
- If a job in `needs` fails or is skipped, its dependants are skipped unless their `if` uses a status function.
- An `if` with no status function implies `success()`.
- A notify job uses `needs: [test, deploy]` and `if: failure()`; for jobs, `failure()` is true if any ancestor failed.
- Data passes between jobs through `jobs.<id>.outputs` and `needs.<id>.outputs`, up to 1 MB per job.

## Model answer
Jobs in a workflow run in parallel on separate runners by default, which is why `deploy` starts alongside `test`. I add `needs: test` to `deploy`. Now it waits for `test` and runs only if `test` succeeded; if `test` fails or is skipped, `deploy` is skipped too.

For notification I add a third job, `notify`, with `needs: [test, deploy]` and `if: failure()`. The status function is the important part. Any job `if` without one gets `success()` added implicitly, so a plain `needs` would skip `notify` exactly when something failed. With `failure()`, the job runs when any job it depends on, directly or through the chain, failed. Its steps post to Slack or Teams with a webhook URL kept in a secret, and include `${{ github.server_url }}/${{ github.repository }}/actions/runs/${{ github.run_id }}` so people can click straight to the run.

If `deploy` needs something from `test`, such as the version it computed, `test` declares it under `outputs:` from a step output, and `deploy` reads `needs.test.outputs.version`. Outputs are strings and capped at 1 MB per job; files go through artifacts.

## Follow-ups
### Why does `if: github.ref == 'refs/heads/main'` on the notify job stop it running after a failure?
Without a status function, `success()` is added implicitly, so the condition is false whenever a dependency failed. Write `if: failure() && github.ref == 'refs/heads/main'`.

### What is the difference between `failure()` and `always()` here?
`always()` runs the job whatever happened, even when the run was cancelled; `failure()` runs it only when a dependency failed. For "tell us about failures" `failure()` is the right one.

## Sources
- Asked in: https://github.com/bregman-arie/devops-exercises/blob/master/topics/cicd/README.md
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobs
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idneeds
- https://docs.github.com/en/actions/reference/workflows-and-actions/expressions#status-check-functions
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idoutputs
