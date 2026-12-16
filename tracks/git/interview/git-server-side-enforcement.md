---
id: git-server-side-enforcement
track: git
level: senior
title: "Developers have a `commit-msg` hook, but bad commits still reach `main`. Design enforcement."
fromLab: git-commit-msg-hook
---
Security wants every commit on `main` to reference a ticket and to contain no secrets. Developers already have a `commit-msg` hook that checks for a ticket id, but non-compliant commits still arrive. Why, and how would you design enforcement that actually holds?

## Key points
- Client hooks are advisory: they are not cloned with the repository, and `git commit --no-verify` skips `pre-commit` and `commit-msg`.
- Share client hooks from a tracked directory with `core.hooksPath`, for fast local feedback, not as the control.
- Enforce on the server: `pre-receive` sees every `<old> <new> <ref>` of a push and can reject all of it; check the new commits with `git rev-list <old>..<new>`.
- `update` runs once per ref, so rules can apply only to `refs/heads/main`.
- `post-receive` cannot reject anything; use it for notifications and CI triggers.
- Plan the emergency path, for example an accepted, logged `INCIDENT-` prefix, instead of letting people disable the check.

## Model answer
Bad commits arrive because client-side hooks cannot be enforced. `.git/hooks` is not part of what is cloned, so a new clone has no hook until someone installs it. Anyone can skip `pre-commit` and `commit-msg` with `--no-verify`. Commits made by tools, rebases or the web editor of a hosting service may never run them. The local hook is still worth having, shared from a tracked `.githooks/` directory with `core.hooksPath`, because it gives feedback before a push. It just is not a control.

The control goes where every change must pass: the server. A `pre-receive` hook gets one line per ref being pushed, `<old> <new> <refname>`, before anything is updated, and a non-zero exit rejects the whole push. For each ref it lists the new commits with `git rev-list <old>..<new>`, or `git rev-list <new> --not --all` for a new branch, where the old value is all zeros. It checks each commit's message for the ticket pattern, and scans the diff with a secret scanner. The `update` hook runs once per ref, so it suits rules that apply only to `refs/heads/main`. `post-receive` runs after the update and cannot reject anything, so it is for notifications and triggering CI.

On a hosted service where I cannot install `pre-receive`, the same checks run as required status checks on pull requests, with branch protection so nothing reaches `main` without them, plus the service's push rules and secret scanning. And I design the exception up front: an urgent fix without a ticket uses an agreed prefix like `INCIDENT-` that the hook accepts and logs for review. Otherwise people find their own bypass, and the rule loses its value.

## Follow-ups
### What does a `pre-receive` hook need to watch out for with force pushes and new branches?
For a new branch the old value is all zeros, so `<old>..<new>` does not work: use `git rev-list <new> --not --all` to get only commits the server does not have yet. For a force push, `<old>..<new>` lists only the new commits, which is the right set to check.

### Why scan for secrets on the server even with a pre-commit scanner?
The pre-commit scanner can be skipped, may be out of date, or may not be installed at all. The server check is the one that cannot be skipped, and the client check only saves a round trip.

## Sources
- Asked in: https://github.com/hemant-dev-8/Git-Enterprise-Patterns-Practices (Q29, Q30) ; https://www.git-tower.com/learn/git/faq/git-interview-questions ; https://www.geeksforgeeks.org/git/git-interview-questions-and-answers/ (Q57, Q69)
- https://git-scm.com/docs/githooks#_pre_commit
- https://git-scm.com/docs/githooks#_commit_msg
- https://git-scm.com/book/en/v2/Customizing-Git-Git-Hooks
- https://git-scm.com/docs/githooks#_description
- https://git-scm.com/docs/githooks#pre-receive
- https://git-scm.com/book/en/v2/Customizing-Git-An-Example-Git-Enforced-Policy
- https://git-scm.com/docs/githooks#update
- https://git-scm.com/docs/githooks#post-receive
