---
id: cicd-secret-precedence
track: cicd
level: beginner
title: The same secret name exists at org, repo and environment level. Which one does a job get?
---
`DEPLOY_TOKEN` is defined as an organization secret, a repository secret and a secret on the `production` environment, each with a different value. Which value does a job get, and when?

## Key points
- Secrets can live at organization, repository and environment level.
- The lowest level wins: environment over repository over organization.
- Limits: 1,000 organization, 100 repository and 100 environment secrets; 48 KB each.
- Environment secrets reach only jobs that reference the environment; with required reviewers, only after one approves.
- Log redaction is automatic but not guaranteed.
- Fork PR runs get no secrets except `GITHUB_TOKEN`.

## Model answer
The most specific level wins: environment over repository over organization. A job with `environment: production` gets the environment's `DEPLOY_TOKEN`. A job in the same workflow without `environment:` never sees environment secrets at all, so it gets the repository value, and the organization value is used only by repositories that do not define their own.

That is the point of environment secrets: the production credential reaches only jobs that declare the production environment, and if the environment has required reviewers, the job does not get it until a reviewer approves. So I keep production credentials on the environment, not on the repo, and the repo or org value is only ever a non-production one.

Limits to remember: 1,000 secrets per organization, 100 per repository, 100 per environment, 48 KB each. Secrets are masked in logs, but GitHub says redaction is not guaranteed, so a step must never print or transform them. And runs for pull requests from forks get no secrets at all apart from `GITHUB_TOKEN`.

## Follow-ups
### Why not store all credentials as one JSON secret?
Redaction relies on exact matches of the whole value, so parts of a structured value can leak into logs unmasked. Use one secret per value.

### A secret over 48 KB, such as a large keystore. What do you do?
Encrypt the file and commit it, and store only the decryption passphrase as a secret; or fetch it at runtime from a secrets manager.

## Sources
- Asked in: https://alexyorke.github.io/beginning-ci-cd-book/chapters/common_github_actions_questions.html
- https://docs.github.com/en/actions/concepts/security/secrets
- https://docs.github.com/en/actions/reference/security/secrets
- https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments#environment-secrets
- https://docs.github.com/en/actions/reference/security/secure-use#use-secrets-for-sensitive-information
- https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#pull_request
