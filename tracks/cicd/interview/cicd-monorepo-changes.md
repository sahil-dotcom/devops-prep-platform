---
id: cicd-monorepo-changes
track: cicd
level: intermediate
title: Monorepo with 20 services. Build and test only what changed
---
A monorepo holds 20 services, and every pull request builds and tests all of them. Design CI that builds and tests only the services a change touches.

## Key points
- `on.<event>.paths` gates the whole workflow, not single jobs.
- A change-detection job (for example `dorny/paths-filter`) exposes outputs per filter, and later jobs use `if: needs.changes.outputs.api == 'true'`.
- `dorny/paths-filter` compares against the PR base for PR events and needs a checkout for push events.
- A JSON list output becomes a dynamic matrix with `fromJSON`.
- Shared code (libraries, lockfiles, the workflow file itself) must be in every dependent filter.
- `dorny/paths-filter` filename outputs can be attacker-influenced on PRs, so never interpolate them into `run:`.

## Model answer
`paths:` under the trigger is the obvious tool, but it decides whether the whole workflow runs, not which jobs run. With one workflow for 20 services it is all or nothing, and 20 workflows each with its own `paths` causes trouble with required checks.

So I run one workflow every time and start with a `changes` job. It uses a change-detection action such as `dorny/paths-filter` with one filter per service, for example `api: ['services/api/**', 'libs/common/**']`. On a pull request it compares against the PR's base; on a push it needs `actions/checkout` first. Each filter becomes a job output, and the service jobs say `needs: changes` and `if: needs.changes.outputs.api == 'true'`.

With 20 services I would rather not write 20 jobs. The action can also output the list of filters that matched as JSON, and a single build job uses `strategy.matrix.service: ${{ fromJSON(needs.changes.outputs.changes) }}`. An empty list needs an `if:` guard so the matrix job is skipped instead of failing.

The filters are where this goes wrong. Shared code, such as a common library, the lockfile and the workflow file itself, must appear in every filter that depends on it; otherwise a change to the library tests nothing.

And a security note: the filenames a PR changes are chosen by its author. If I use the action's file-list outputs, they go into an `env:` variable, never straight into a `run:` script with `${{ }}`, or a crafted filename becomes a shell injection.

## Follow-ups
### How do you keep a required check meaningful when the job is skipped?
A job skipped by its `if:` reports Success, but a workflow skipped by a path filter leaves its required check Pending. So require one final gate job that always runs and fails if any service job failed or was cancelled.

## Sources
- Asked in: https://adhdecode.com/interviews/github-actions/monorepo-path-filtering/ ; https://adhdecode.com/interviews/github-actions/matrix-builds-dynamic-strategy/
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#onpushpull_requestpull_request_targetpathspaths-ignore
- https://github.com/dorny/paths-filter
- https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/run-job-variations#using-an-output-to-define-two-matrices
- https://docs.github.com/en/actions/reference/security/secure-use#good-practices-for-mitigating-script-injection-attacks
- https://docs.github.com/en/enterprise-cloud@latest/pull-requests/how-tos/merge-and-close-pull-requests/troubleshooting-required-status-checks#handling-skipped-but-required-checks
