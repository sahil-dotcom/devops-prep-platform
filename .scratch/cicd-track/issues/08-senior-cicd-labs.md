# 08: Senior CI/CD Labs

**What to build:** The Learner can do the Senior Labs from the syllabus, each verified by self-test.

Source: [the CI/CD Track spec](../spec.md), syllabus and its content notes; research Part 3, L7, L8, L11 and L12.

**Blocked by:** 04, 07

**Status:** done

- [x] `cicd-safe-pr-target` (break-and-fix): `lint` clean; PR code runs only under `pull_request` with no `write`; nothing under `pull_request_target` or `workflow_run` checks out the PR head; the commenting workflow has `pull-requests: write` and no other `write`. Its Solution downloads the artifact with `actions: read`, `github-token` and the triggering run's id; no untrusted value (PR title, body, head ref) inline in `run:`
- [x] `cicd-oidc-deploy` (lab): `lint` clean; no static AWS keys; `id-token: write` on `deploy` only; `configure-aws-credentials` with `role-to-assume` and `aws-region`; `deploy` uses the `production` environment, needs `test` and runs only on `main`; the trust policy pins `aud` and the exact environment `sub` under `StringEquals`. The Lab text says it assumes the name-based `sub` format; the check also accepts the ID-based form. No AWS access
- [x] `cicd-reusable-secrets` (break-and-fix): `lint` clean; no `secrets: inherit`; the callee declares a required `registry_token` secret and a `registry` input; the caller passes exactly those; the callee no longer reads the caller's `env`; the calling job's permissions are exactly `contents: read` and `packages: write`
- [x] `cicd-reusable-outputs` (lab): `lint` clean, including an undefined output name downstream; the callee job exposes `tag`; the workflow output `image-tag` maps to it; `deploy` needs `build` and reads `needs.build.outputs.image-tag`
- [x] Each has instructions, ordered hints, a Solution folder and `solution.md`, and passes self-test with its `selftest.json`

## Comments

- 2026-12-16: Two choices beyond the criteria above. `cicd-safe-pr-target` adds a criterion `downloads-results`: the commenting job downloads with `actions/download-artifact`, `run-id` from `github.event.workflow_run.id`, a `github-token` and `actions: read`, and `pr.yml` uploads the artifact, so a pass describes a split that works on GitHub; the commenting step is found by its `gh pr comment`. `cicd-oidc-deploy`'s `id-token-scoped` also requires `contents: read` and no other `write` on `deploy`, as the research's L8 does. The ID-based `sub` form is accepted only with both IDs (`repo:example-org@<n>/example-app@<n>:environment:production`). No grader change was needed.
