---
id: cicd-test-workflow-changes
track: cicd
level: senior
title: How do you test workflow changes before they hit 50 repos, without pushing and praying?
---
You own the shared reusable workflows that 50 repositories call. Today the only way anyone tests a change is to push it and watch what breaks. Design a testing strategy that catches problems before a new version reaches the callers.

## Key points
- actionlint checks syntax, expression types, context availability, script injection, permissions, and local caller and callee contracts, offline.
- Its action-input checks only cover major-version refs like `@v4`. The docs do not mention SHA refs; that it skips SHA pins comes from a local test with actionlint 1.7.12.
- act runs workflows locally in Docker, including local and remote reusable workflows.
- act ignores `concurrency`, `permissions`, `environment`, `timeout-minutes` and `continue-on-error`, and has no OIDC URL.
- Once a `workflow_dispatch` workflow is on the default branch, it can be dispatched on any branch to test a change for real.

## Model answer
I test in layers, from cheap and offline to slow and real.

Static first. actionlint runs on every PR to the shared workflow repo, and in pre-commit. It needs no network and catches most mistakes: bad syntax, mistyped expressions, a context used where it is not available, script injection from untrusted input, unknown permissions. It also checks a caller's `with:` and `secrets:` against the callee's declared `inputs` and `secrets`, but only for local `./` callees. So the shared repo keeps sample caller workflows next to the callees, one per supported way of calling them, and actionlint compares them on every change. A renamed or retyped input then fails in the shared repo, not in 50 others. One gap: actionlint checks the inputs of popular actions only for major-version refs like `@v4`; in my test it did not check SHA-pinned ones.

Then run locally. act runs the sample callers in Docker, including the reusable workflows they call, so I see the steps actually execute. I know its limits: it ignores `concurrency`, `permissions`, `environment`, `timeout-minutes` and `continue-on-error`, and it has no OIDC URL. Anything about permissions, approvals or cloud login act cannot prove.

Then real runs on GitHub, before release. The sample callers also have a `workflow_dispatch` trigger. Once that workflow is on the default branch, I can dispatch it on my feature branch, which runs the changed callee for real with real permissions and environments. A few volunteer repos then move to a release candidate tag before the release tag.

Finally, release discipline limits what a mistake can reach. Callers pin a release tag or SHA, never `main`, so a change reaches nobody until it is tagged and they move to it.

## Follow-ups
### Can act prove your environment approval works?
No. act ignores `job.environment`, so there are no environment-scoped secrets and no approvals. Only a real run on GitHub can show that.

### Why can't you dispatch the new test workflow on your branch straight away?
A `workflow_dispatch` workflow has to exist on the default branch before it can be dispatched at all. After that it can be run on any branch.

## Sources
- Asked in: https://adhdecode.com/interviews/github-actions/reusable-workflows-composition/
- https://github.com/rhysd/actionlint/blob/main/docs/checks.md
- https://github.com/rhysd/actionlint/blob/main/docs/checks.md#check-inputs-and-secrets-in-workflow-call
- https://github.com/rhysd/actionlint/blob/main/docs/checks.md#check-popular-action-inputs
- https://github.com/nektos/act
- https://github.com/nektos/act/blob/master/pkg/runner/reusable_workflow.go
- https://nektosact.com/not_supported.html
- https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#workflow_dispatch
- Unverified: that actionlint skips SHA-pinned actions comes from a local test with actionlint 1.7.12, not its docs. Volunteer repos on a release candidate tag is practice, not traced to a primary source.
