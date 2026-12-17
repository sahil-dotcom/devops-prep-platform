---
id: cicd-leaked-secret
track: cicd
level: intermediate
title: A workflow change printed a production API key into public Actions logs
---
A developer added a debugging step that printed environment variables, including a base64-encoded copy of a production API key, and the run's logs are public. What do you do now, and how do you stop it happening again?

## Key points
- Rotate the secret and delete the log; GitHub says to do both when a secret appears unredacted.
- Redaction is not guaranteed because values can be transformed (base64, URL encoding, JSON).
- Register derived values with `::add-mask::`; do not store structured data as one secret.
- The runner can only redact secrets used in the current job.
- Prevent recurrence: CODEOWNERS on `.github/workflows`, environment reviewers for production secrets, least-privilege tokens.

## Model answer
The key is compromised the moment it is readable in a public log, so the first step is to rotate it: issue a new key, update the secret, revoke the old one. Then delete the run's logs. GitHub's guidance is to do both whenever a secret shows up unredacted; deleting the log alone is not enough, because someone may already have copied it.

Why the redaction did not catch it: the runner masks the exact values of the secrets used in the current job. A base64, URL-encoded or JSON-wrapped copy is a different string, so it is printed in clear. Redaction is a safety net, not a guarantee. If a workflow must derive a value from a secret, it registers the derived value with `echo "::add-mask::$VALUE"` before anything can print it. And structured data such as a JSON blob should not be stored as one secret, because its individual fields will not be masked.

To stop it happening again:
- CODEOWNERS on `.github/workflows/` so workflow changes need review from the platform team.
- Production secrets as environment secrets on a `production` environment with required reviewers, so a PR's workflow cannot read them at all.
- Least-privilege `permissions` on the `GITHUB_TOKEN`, so a leaked token can do little.
- No "print all env" debugging steps; use debug logging on a re-run instead.

## Follow-ups
### Why did a base64 copy of the secret show in clear text?
Redaction matches the exact value; derived values are different strings and must be masked separately with `::add-mask::`.

## Sources
- Asked in: https://adhdecode.com/interviews/github-actions/secrets-environments-deployment-rules/ ; https://adhdecode.com/interviews/github-actions/security-hardening-supply-chain/
- https://docs.github.com/en/actions/reference/security/secure-use#use-secrets-for-sensitive-information
- https://docs.github.com/en/actions/concepts/security/secrets
- https://docs.github.com/en/actions/reference/security/secure-use#using-codeowners-to-monitor-changes
- https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments#environment-secrets
