---
id: cicd-slow-flaky-ci
track: cicd
level: intermediate
title: CI takes 45 minutes and fails often. Make it fast and reliable
fromLab: cicd-speed-up-ci
file: .github/workflows/ci.yml
---
Here is the CI workflow you sped up. On a bigger project the same pipeline now takes 45 minutes and fails often, and developers have stopped waiting for it. What do you change, and in what order?

## Key points
- Cache dependencies with a key from `hashFiles` of the lockfile and prefix `restore-keys`, or the built-in cache of `setup-node`/`setup-python`/`setup-java`.
- Cache budget: 10 GB per repo, eviction after 7 days without access.
- Split independent work into parallel jobs and matrix shards; jobs run in parallel unless `needs` says otherwise.
- Cancel superseded runs with `concurrency` and `cancel-in-progress`.
- Set realistic `timeout-minutes` so hung jobs fail early instead of after 360 minutes.
- Parallelism is capped by plan: 20 concurrent jobs on Free, 40 Pro, 60 Team, 500 Enterprise (standard runners).

## Model answer
First I measure: which jobs and steps take the time, and which ones fail. Then I fix the cheap, certain wins before anything clever.

Dependencies first. In this workflow `actions/cache@v4` keeps `~/.cache/pip` under the key `pip-${{ runner.os }}-${{ hashFiles('app/requirements.txt') }}`, with `restore-keys: pip-${{ runner.os }}-`. The key only changes when the lockfile changes, and on a new lockfile the prefix still restores the newest older cache, so the install only fetches what is new. `setup-python` (and `setup-node`, `setup-java`) can do the same with `cache: pip`. The repo has 10 GB of cache, and an entry nobody touches for 7 days is evicted, so I cache dependencies, not whole build trees.

Then shape. One 45-minute serial job becomes several jobs: lint, unit tests and build run in parallel because jobs only wait for each other when `needs` says so, and a slow test suite is split into matrix shards. That parallelism is capped by the plan: 20 concurrent jobs on Free, 40 on Pro, 60 on Team, 500 on Enterprise for standard runners, so a 50-shard matrix on Free just queues.

Then waste. A `concurrency` group on `${{ github.workflow }}-${{ github.head_ref || github.ref }}` with `cancel-in-progress` for pull requests cancels the run for a commit that has already been superseded, so five quick pushes cost one run, not five.

For reliability, every job gets a realistic `timeout-minutes` (15 here). The default is 360, so a hung test holds a runner for six hours before anyone sees a failure. Flaky tests I treat separately: re-run with debug logging, quarantine, and fix the cause rather than retry forever.

## Follow-ups
### How do you handle cache invalidation?
The key changes when the lockfile hash changes, so a new lockfile writes a new cache. `restore-keys` give a partial warm start from the newest older cache, and `cache-hit` is `true` only on an exact key match, so the install step must still run on a partial hit.

### You raised the matrix to 50 shards and the run got slower on the Free plan. Why?
Free allows 20 concurrent jobs on standard runners, so 30 shards wait in the queue, and every shard pays its own checkout and setup. Fewer, larger shards (or `max-parallel` to match the cap) are faster.

## Sources
- Asked in: https://hammadhaqqani.github.io/devops-interview-handbook/scenarios/ci-pipeline-optimization.html ; https://adhdecode.com/interviews/github-actions/debugging-and-troubleshooting/
- https://docs.github.com/en/actions/reference/workflows-and-actions/dependency-caching#cache-key-matching
- https://docs.github.com/en/actions/reference/workflows-and-actions/dependency-caching#setup--actions-for-specific-package-managers
- https://docs.github.com/en/actions/reference/workflows-and-actions/dependency-caching#usage-limits-and-eviction-policy
- https://docs.github.com/en/actions/reference/workflows-and-actions/dependency-caching#input-parameters-for-the-cache-action
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobs
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idstrategymatrix
- https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/control-workflow-concurrency
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idtimeout-minutes
- https://docs.github.com/en/actions/reference/limits
