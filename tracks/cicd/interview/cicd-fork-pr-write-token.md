---
id: cicd-fork-pr-write-token
track: cicd
level: senior
title: Fork contributors' PRs need an automatic label and comment, which need a write token. Design it safely
fromLab: cicd-safe-pr-target
file: .github/workflows/pr-comment.yml
---
Your public repository gets pull requests from forks. Maintainers want every PR tested, labelled and commented on automatically with the result. On `pull_request`, a fork's PR gets a read-only token, so the comment fails. Someone proposes switching the workflow to `pull_request_target`. Here is the commenting workflow you ended up with in the Lab. Design it safely.

## Key points
- `pull_request_target` runs in the base repo's default-branch context with its secrets and its token.
- Checking out and executing PR code under it is a "pwn request"; checked-out code may only be inspected as data.
- Build commands like `npm install` run attacker code too, and `persist-credentials` defaults to true, leaving the token on disk.
- Split it: an untrusted `pull_request` workflow builds and uploads results; a privileged `workflow_run` workflow consumes them and treats the artifacts as untrusted.
- Label gating ("safe to test") is racy and only a stopgap.
- `pull_request_target` gets read-only cache access, and GitHub is adding a default policy blocking it in public repos (enforcement from 2026-12-02).

## Model answer
`pull_request_target` solves the token problem by running the workflow as the base repository: the workflow file comes from the default branch, and the run gets the repo's secrets and a token that can write. That is safe only while it never runs the PR's code. The moment it checks out the PR head and runs tests, or even `npm install`, whose install scripts are attacker code, a stranger's PR executes with write access and secrets. That is a "pwn request". `actions/checkout` also leaves the token on disk by default (`persist-credentials` is true), so any later step can read it.

So I split the work in two, as in the Lab. `pr.yml` runs on `pull_request` with `permissions: contents: read`. It checks out and tests the PR's code; for a fork it gets no secrets and a read-only token, so nothing can be stolen. It writes the PR number and the test outcome to files and uploads them as an artifact.

`pr-comment.yml` runs `on: workflow_run` when the `PR` workflow completes. It runs from the default branch with `pull-requests: write` and `actions: read`, and no other permission. It never checks out PR code. It downloads the artifact from the other run with `run-id` and `github-token`, and because PR code wrote that artifact, it treats it as untrusted data: the PR number must be digits and the outcome one of the known values before `gh pr comment` uses them. Untrusted strings like the PR title go through `env:` and are quoted in the script, never pasted into `run:` with `${{ }}`.

A "safe to test" label that maintainers add is racy (the PR can change after labelling) and only a stopgap. GitHub is also moving against `pull_request_target`: it gets read-only cache access, and a default policy blocking it in public repos is being enforced from 2026-12-02.

A note on sources: no public interview page I found names `pull_request_target`; this question adapts the closest fork-security wording.

## Follow-ups
### You fixed the workflow on `main`. Is the hole closed?
Not for PRs opened before the fix if they still run the old workflow version. Close or rebase them.

### Why must `pr-comment.yml` validate the artifact?
The PR's code wrote it, so it can contain anything. Used unchecked in a privileged job, it becomes an injection path.

## Sources
- Asked in (close wording only; no interview page naming `pull_request_target` was found): https://alexyorke.github.io/beginning-ci-cd-book/chapters/common_github_actions_questions.html
- https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#pull_request_target
- https://docs.github.com/en/actions/reference/security/securely-using-pull_request_target
- https://securitylab.github.com/resources/github-actions-preventing-pwn-requests/
- https://docs.github.com/en/actions/reference/security/secure-use#mitigating-the-risks-of-untrusted-code-checkout
