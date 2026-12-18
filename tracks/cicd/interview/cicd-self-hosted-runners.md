---
id: cicd-self-hosted-runners
track: cicd
level: senior
title: Public repo, self-hosted runners, PRs from strangers. What is your runner security model?
---
Your public repository runs CI on self-hosted runners in your own network, because the builds need a GPU. Anyone on the internet can open a pull request. What is your security model for those runners?

## Key points
- Workflows on fork PRs need approval: by default for first-time contributors; the stricter "all external contributors" setting is available.
- Self-hosted runners are not isolated like GitHub-hosted ones, so treat environment secrets on them with care.
- Use isolated, ephemeral runners, especially when they are self-hosted.
- On self-hosted runners `GITHUB_TOKEN` refreshes for up to 24 hours, while a job can run for 5 days.
- A called reusable workflow can use the caller's self-hosted runners only when both have the same owner.

## Model answer
A pull request is code from a stranger, and CI runs it. On a GitHub-hosted runner that code lands in a fresh VM that is thrown away after the job. On a self-hosted runner it lands on a machine in my network that may keep state between jobs, so a malicious PR can leave a backdoor for the next job, read what earlier jobs left on disk, or reach internal services. GitHub's own advice is to be careful with self-hosted runners on public repositories for exactly this reason.

First gate: approval. By default workflows from first-time contributors wait for a maintainer to approve them. For a public repo on self-hosted runners I switch to requiring approval for all external contributors, because the default lets anyone with one previously merged contribution through. Approval is a human reading the diff, including changes to the workflow files themselves, before it runs.

Second, the runners. Each runner is ephemeral: it takes one job and is destroyed, so nothing persists from one PR to the next. It runs in an isolated network segment with no route to internal systems and only the egress it needs. Untrusted PR jobs use their own runner group, separate from the runners that deploy or hold secrets; environment secrets never go to a job that could run on an untrusted runner.

Third, limit what a job can take with it. Each job gets minimal `permissions`. On self-hosted runners the `GITHUB_TOKEN` keeps refreshing for up to 24 hours while a job may run for up to 5 days, so I set a short `timeout-minutes` on every job rather than relying on the token expiring. And a reusable workflow from another owner cannot use my self-hosted runners, which keeps the runners reserved for my own workflows.

## Follow-ups
### A contributor with one merged typo fix opens a malicious PR. Does approval stop it?
Not under the default setting: users with any previously merged commit or PR skip the first-time contributor approval. Requiring approval for all external contributors closes that gap.

### Why ephemeral runners and not just cleaning the workspace after each job?
A job can change more than its workspace: installed tools, caches, background processes, credentials in the home directory. Only a fresh machine per job guarantees none of it carries over.

## Sources
- Asked in: https://alexyorke.github.io/beginning-ci-cd-book/chapters/common_github_actions_questions.html
- https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/enabling-features-for-your-repository/managing-github-actions-settings-for-a-repository
- https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments#environment-secrets
- https://docs.github.com/en/actions/reference/security/securely-using-pull_request_target
- https://docs.github.com/en/actions/concepts/security/github_token
- https://docs.github.com/en/actions/reference/limits
- https://docs.github.com/en/actions/reference/workflows-and-actions/reusable-workflows#limitations-of-reusable-workflows
- Unverified: the network isolation, separate runner groups and the second Follow-up are standard practice, not traced to a primary source.
