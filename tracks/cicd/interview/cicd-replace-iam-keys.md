---
id: cicd-replace-iam-keys
track: cicd
level: intermediate
title: 80 workflows share one IAM user's access keys. Replace them
fromLab: cicd-oidc-deploy
file: .github/workflows/deploy.yml
---
Here is the deploy workflow you moved to OIDC. Across the organization, 80 other workflows still deploy to AWS with the access keys of one IAM user, stored as repository secrets. How do you replace those keys, and what does each workflow need?

## Key points
- OIDC gives a short-lived token per job, so no long-lived cloud keys live in GitHub.
- The job needs `permissions: id-token: write` (plus `contents: read` for checkout).
- IAM provider `https://token.actions.githubusercontent.com`, audience `sts.amazonaws.com`.
- The role trust policy must condition on `:sub` (for example `repo:org/repo:environment:production`) and `:aud`; at least one condition is mandatory.
- `aws-actions/configure-aws-credentials` with `role-to-assume` and `aws-region`.
- Rotate and delete the old keys after cut-over.

## Model answer
One IAM user's keys in 80 workflows is one long-lived credential that never expires, that any of those repos can leak, and that gives all of them the same access. I replace it with OpenID Connect: each job asks GitHub for a short-lived signed token, and AWS STS trades it for temporary credentials of a role. Nothing long-lived is stored in GitHub at all.

On the AWS side, once per account: an IAM OIDC identity provider for `https://token.actions.githubusercontent.com` with the audience `sts.amazonaws.com`. Then one role per repo and environment (or per group of repos with the same needs), each with only the permissions that deploy needs, instead of one user that can do everything any of the 80 can.

The trust policy is where the security is. It allows `sts:AssumeRoleWithWebIdentity` from that provider with `StringEquals` on `token.actions.githubusercontent.com:aud` = `sts.amazonaws.com` and `token.actions.githubusercontent.com:sub` = `repo:example-org/example-app:environment:production`. The `sub` condition is what stops any other repository, branch or pull request from assuming the role.

In each workflow, like this `deploy` job: `permissions: id-token: write` so the job may request the token, `contents: read` for the checkout, and nothing else; the workflow-level default stays `contents: read`, so the `test` job cannot request a token. Then `aws-actions/configure-aws-credentials` with `role-to-assume` and `aws-region` and no keys. Because the job also has `environment: production`, the `sub` claim names the environment, and the environment's reviewers and branch rules gate who gets the credentials.

I migrate in waves, watch CloudTrail for the IAM user's keys still being used, and once nothing uses them, deactivate them, delete them and remove the secrets from every repo.

## Follow-ups
### The trust policy says `repo:org/*`. What is wrong?
Any repository and branch in the org can assume the role, including a pull request branch in a repo that has nothing to do with deploys. Pin `sub` to the repo and to an environment or branch, with `StringEquals`.

## Sources
- Asked in: https://adhdecode.com/interviews/github-actions/oidc-cloud-authentication/
- https://docs.github.com/en/actions/concepts/security/openid-connect
- https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments/oidc-in-aws
- https://docs.github.com/en/actions/reference/security/secure-use#use-secrets-for-sensitive-information
