---
id: cicd-token-permissions
track: cicd
level: beginner
title: How do you lock down what a workflow's token can do?
fromLab: cicd-least-privilege
file: .github/workflows/ci.yml
---
Here is the workflow you fixed in the least-privilege Lab: it tests, comments on pull requests and uploads a release asset. How do you make sure its `GITHUB_TOKEN` can do only what each job needs?

## Key points
- A fresh `GITHUB_TOKEN` is created for each job and expires when the job ends.
- New personal repositories default to the restricted setting (read for `contents` and `packages`); organization repositories inherit the organization's setting.
- Setting any permission sets every unspecified one to `none`; set `contents: read` at the top and grant `write` per job.
- `id-token` accepts only `write` or `none`.
- Fork PRs get a read-only token.

## Model answer
Every job gets its own `GITHUB_TOKEN`, created when the job starts and expired when it ends, so the question is only what each job's token may do. The default comes from the repository or organization setting: new personal repositories default to the restricted one, read for `contents` and `packages`, but an older repository or an organization may still give write to everything. I do not rely on the setting; I declare permissions in the workflow.

At the top I write `permissions: {contents: read}`. Listing any scope sets every scope I did not list to `none`, so that one line means "read the code, nothing else" for every job without its own block. That is all `test` needs.

Jobs that need more get their own block, and a job block replaces the workflow-level one rather than adding to it. `comment` gets `permissions: {pull-requests: write}`, which is enough for `gh pr comment`, and it has no `contents` at all because it never checks out the code. `release` gets `permissions: {contents: write}` to upload the asset. So a compromised test dependency runs with a read-only token, and only the two small jobs can write.

Two details: `id-token` accepts only `write` or `none`, and I grant `write` only to a job that does OIDC to a cloud. Pull requests from forks always get a read-only token whatever the workflow asks for.

## Follow-ups
### A workflow pushes a tag with `GITHUB_TOKEN`, but the release workflow on `push: tags` never starts. Why?
Events created by `GITHUB_TOKEN` do not create new runs, which prevents recursive workflows. Exceptions: `workflow_dispatch` and `repository_dispatch` always create runs, and `pull_request` events with the `opened`, `synchronize` or `reopened` types create runs that wait for approval. Otherwise use a GitHub App token.

### Why not `permissions: write-all` and trust the code?
Every action and dependency in the job can use the token. With write to everything, one compromised third-party action can push code or tamper with releases.

## Sources
- Asked in: https://www.datacamp.com/blog/devops-interview-questions
- https://docs.github.com/en/actions/concepts/security/github_token
- https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/enabling-features-for-your-repository/managing-github-actions-settings-for-a-repository
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#permissions
- https://docs.github.com/en/actions/reference/security/secure-use#using-third-party-actions
- https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#pull_request
