---
id: cicd-scope-cloud-roles
track: cicd
level: senior
title: Any workflow in the repo can assume any cloud role, and a frontend change reached the prod database
fromLab: cicd-oidc-deploy
file: trust-policy.json
---
Your workflows authenticate to AWS with OIDC, but the roles' trust policies match `repo:example-org/*`. Any workflow in any repo, on any branch, can assume any role, and a frontend change ended up touching the production database. Here is the trust policy you wrote in the Lab. How do you scope who can assume which role?

## Key points
- Condition each role's trust policy on `sub` (repo plus environment or branch) and `aud`; at least one condition is required.
- Use environment-based subjects (`repo:ORG/REPO:environment:prod`) so only jobs that passed the environment's rules can assume the prod role.
- The token's `job_workflow_ref` claim names the reusable workflow that ran, but AWS does not support custom OIDC claims, so restricting a role to one central deploy workflow through the trust policy is unverified; use the environment subject instead.
- New repos (after 2026-07-15) use an immutable `sub` with owner and repo ids; trust policies must match that format.
- Grant `id-token: write` only on deploy jobs.

## Model answer
The trust policy is the only thing deciding who gets a role, and `StringLike` on `repo:example-org/*` says "anyone in the org". I tighten every role's trust policy to the exact subject and audience, with `StringEquals`: `token.actions.githubusercontent.com:aud` is `sts.amazonaws.com`, and `token.actions.githubusercontent.com:sub` is `repo:example-org/example-app:environment:production` for the production role. AWS requires at least one condition; leaving them loose is what caused this.

The environment subject is the strong form. A job only gets that `sub` when it declares `environment: production`, and the environment's protection rules (required reviewers, allowed branches) must pass before the job runs. So the prod role can be assumed only by a job that went through the production gate, in that one repo. Each role gets its own subject: the frontend's deploy role trusts the frontend repo's environment and nothing else, and the database role trusts only the backend's production environment. A branch subject like `ref:refs/heads/main` works too, but any workflow on `main` matches it.

You might want to say "only our central deploy workflow may assume this". The token carries a `job_workflow_ref` claim naming the reusable workflow that ran, but GitHub's AWS guide says custom claims are not supported in AWS, so I would not rely on that in a trust policy; the environment subject is the dependable control.

Two more things. Repos created after 2026-07-15 get an immutable `sub` built from owner and repo ids, so trust policies have to match whichever format the repo uses. And `id-token: write` goes only on the deploy job, as in the Lab, so the test job cannot request a token at all.

## Follow-ups
### How do you prove which teams deployed to prod last month?
CloudTrail `AssumeRoleWithWebIdentity` events per role, joined with each environment's deployment history.

### Why `StringEquals` and not `StringLike` with a wildcard?
A wildcard in `sub` matches more repos, branches or environments than you meant. Exact matching gives one role to one subject.

## Sources
- Asked in: https://adhdecode.com/interviews/github-actions/oidc-cloud-authentication/
- https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments/oidc-in-aws
- https://docs.github.com/en/actions/concepts/security/openid-connect
- https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments#required-reviewers
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#permissions
- Unverified: restricting an AWS role to one reusable workflow through `job_workflow_ref`, and the CloudTrail audit in the first Follow-up, were not confirmed against a primary source.
