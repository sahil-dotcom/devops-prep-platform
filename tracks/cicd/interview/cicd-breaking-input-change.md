---
id: cicd-breaking-input-change
track: cicd
level: senior
title: A renamed input in the shared workflow broke all 50 callers for an hour
fromLab: cicd-reusable-inputs
file: .github/workflows/ci.yml
---
Someone renamed `python-version` to `python` in the shared reusable workflow and merged it to `main`. All 50 services that call it, like the `ci.yml` here, went red for an hour. Why did it break them all at once, and how do you stop it happening again?

## Key points
- Passing an input the callee does not declare is an error, and a missing required input fails the call.
- Caller values must match the declared input type.
- Callers pinned to a SHA or release tag are not hit by a change on `main`.
- actionlint reports missing, undefined and mistyped inputs and secrets, but only for local `./` callees.
- Treat inputs as an API: add new optional inputs, deprecate old ones, break only with a new major tag.
- Test the callee in its own repo with sample callers (actionlint, and act for local callees) before tagging.

## Model answer
Two things combined. The callers referenced the shared workflow at `@main`, so every caller picked up the change on its next run. And the change broke the contract: each caller still passed `python-version` in `with:`, which the callee no longer declares, so the call errors; and the new required input was missing, which fails the call too.

First fix: callers pin a release tag or a SHA, never a branch. A change on `main` then reaches nobody until it is released and callers move to it.

Second, I treat the inputs as a public API. Adding an optional input with a default is safe. Renaming or removing one, or making one required, is a breaking change: keep the old input working alongside the new one, mark it deprecated in its description, and drop it only in a new major tag such as `v2`, so callers move when they are ready. Types are part of the contract too: a caller passing a string where the callee declares `boolean` fails.

Third, test the callee before tagging. In its own repo I keep sample caller workflows that use it through a local `./` path. actionlint checks their `with:` and `secrets:` against the callee's declared inputs and secrets, offline, and act can run them locally. That is the same check the Lab relies on when actionlint compares `ci.yml` with `python-ci.yml`. That check does not work across repos, which is why the sample callers live next to the callee.

## Follow-ups
### Why can actionlint not catch this for remote callers?
Its caller-side input and secret checks only work for local reusable workflows referenced with `./`.

### A caller passes `python-version: 3.10` unquoted. What goes wrong?
YAML reads it as the number 3.1, so the callee gets the wrong version. Quote version strings.

## Sources
- Asked in: https://adhdecode.com/interviews/github-actions/reusable-workflows-composition/
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#onworkflow_callinputs
- https://docs.github.com/en/actions/how-tos/reuse-automations/reuse-workflows#using-inputs-and-secrets-in-a-reusable-workflow
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_iduses
- https://github.com/rhysd/actionlint/blob/main/docs/checks.md#check-inputs-and-secrets-in-workflow-call
- https://github.com/nektos/act/blob/master/pkg/runner/reusable_workflow.go
- Unverified: treating inputs as a versioned API (add, deprecate, break only in a major tag) is common practice, not traced to a primary source.
