---
id: cicd-flaky-test
track: cicd
level: intermediate
title: A test fails one run in ten. What do you do in the pipeline?
---
One test in the suite fails roughly one run in ten, with no code change in between. People have started clicking "Re-run" until it goes green. What do you do about it in the pipeline?

## Key points
- Re-run failed jobs (or one job) within 30 days, at most 50 re-runs per run; dependent jobs re-run too.
- Re-run with "Enable debug logging" (`gh run rerun --debug`) for runner diagnostic and step debug logs.
- Re-runs use the original `GITHUB_SHA`, `GITHUB_REF` and the original actor's privileges.
- Quarantine known-flaky tests in a separate job with `continue-on-error: true`, so they report without blocking.
- Always upload test reports with `if: ${{ !cancelled() }}` so failures are inspectable.
- Track the flake rate and fix root causes (shared state, time, network) rather than retrying forever.

## Model answer
A re-run is a tool for diagnosis, not a fix. GitHub lets you re-run all jobs, only the failed ones, or a single job, for up to 30 days after the run and at most 50 times per run; the jobs that depend on a re-run job run again too. A re-run uses the original `GITHUB_SHA` and `GITHUB_REF`, so it tests exactly the same code, which is what makes "it passed the second time" a sign of flakiness rather than a fix.

To find the cause I re-run the failed job with "Enable debug logging" (or `gh run rerun <id> --debug`), which adds the runner diagnostic logs and step debug logs. I also make sure the test reports are always there to read: the upload step gets `if: ${{ !cancelled() }}`, so it runs after a failing test step instead of being skipped with the rest of the job.

While the fix is in progress, I quarantine the test: move it into its own job with `continue-on-error: true`. It still runs and reports, but it no longer blocks merges, and the main test job is trustworthy again. Quarantine has an owner and an end date; otherwise it becomes a graveyard.

Then I fix the root cause. Flaky tests usually share state between tests, depend on time or ordering, or call the network. I track the flake rate per test so I can see whether it is getting better, instead of adding automatic retries that hide it forever.

One caveat with re-runs: they run with the privileges of the person who triggered the original run, so re-running someone else's run is not a way to get more access.

## Follow-ups
### A step has `continue-on-error: true`. How do you still detect that it failed?
`steps.<id>.outcome` is `failure` while `steps.<id>.conclusion` is `success`. A later step can check `steps.<id>.outcome == 'failure'` to report or annotate it.

## Sources
- Asked in: https://hammadhaqqani.github.io/devops-interview-handbook/scenarios/ci-pipeline-optimization.html ; https://adhdecode.com/interviews/github-actions/debugging-and-troubleshooting/
- https://docs.github.com/en/actions/how-tos/manage-workflow-runs/re-run-workflows-and-jobs
- https://docs.github.com/en/actions/reference/limits
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idstrategyfail-fast
- https://docs.github.com/en/actions/reference/workflows-and-actions/expressions#status-check-functions
- https://docs.github.com/en/actions/concepts/workflows-and-actions/workflow-artifacts
- https://docs.github.com/en/actions/reference/workflows-and-actions/contexts#steps-context
