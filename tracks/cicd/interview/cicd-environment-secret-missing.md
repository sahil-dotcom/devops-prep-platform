---
id: cicd-environment-secret-missing
track: cicd
level: intermediate
title: The prod job was approved, but it cannot see an environment secret the UI shows as configured
fromLab: cicd-reusable-secrets
file: .github/workflows/publish.yml
---
Here is the reusable publish workflow you fixed. The team moved the registry token into an environment secret on `production`, and the settings page shows it as configured. A release was approved for production, but the publish job logs in with an empty token. Why can the job not see the secret, and how do you fix it?

## Key points
- Environment secrets go only to jobs that reference that environment.
- A job that calls a reusable workflow cannot use `environment`; it must be set on the job inside the callee.
- With `secrets:` declared explicitly in the callee, only declared secrets are passed; `secrets: inherit` passes org, repo and environment secrets.
- Deployment branch rules can block the ref even when the secret exists.
- Secrets cannot be read in `if:` (not in `jobs.<id>.if` or `steps.if` availability).

## Model answer
An environment secret is handed only to a job that references that environment with `environment:`. "Configured" in the settings page says the secret exists, not that this job gets it.

Here the job that does the work is `publish` inside `publish.yml`, a called workflow. The calling job in `release.yml` cannot carry `environment:`: a job that calls a reusable workflow supports only a short list of keywords, and `environment` is not one of them, so `on: workflow_call` has no way to receive environment secrets from the caller. The fix is to put `environment: production` on the `publish` job inside `publish.yml`. Then that job is the one that waits for approval, and it can read the environment's secrets itself. The docs say that when a reusable workflow sets `environment` at job level, the environment secret is used rather than one passed by the caller.

The secret interface matters too. `publish.yml` declares `registry_token` under `on: workflow_call: secrets:`, so the caller passes only that one, by name. `secrets: inherit` would pass the repository, organization and environment secrets the caller can see, but that hands every secret to the callee and all its actions, which is what the Lab removed. I keep the explicit interface and get the environment secret from the environment the callee's job references.

Two more things I check. The environment's deployment branches and tags rules: this workflow runs on `v*` tags, and if `production` allows only `main`, the job cannot use the environment even though the secret exists. And whether any condition tries to test the secret, such as `if: secrets.REGISTRY_TOKEN != ''`: the `secrets` context is not available in `jobs.<id>.if` or `steps.if`. To branch on it, map it into an `env:` variable and test that.

## Follow-ups
### How do you require two different people to approve production?
Required reviewers need only one of the listed people to approve. A second gate needs a custom deployment protection rule from a GitHub App (at most 6 protection rules can be enabled on an environment at the same time; the docs do not say whether required reviewers and the wait timer count toward the 6), or a second environment with its own reviewers that a later job must pass through.

## Sources
- Asked in: https://adhdecode.com/interviews/github-actions/secrets-environments-deployment-rules/
- https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments#environment-secrets
- https://docs.github.com/en/actions/how-tos/reuse-automations/reuse-workflows#using-inputs-and-secrets-in-a-reusable-workflow
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idsecretsinherit
- https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments#deployment-branches-and-tags
- https://docs.github.com/en/actions/reference/workflows-and-actions/contexts#context-availability
- https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments#required-reviewers
- https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments#custom-deployment-protection-rules
