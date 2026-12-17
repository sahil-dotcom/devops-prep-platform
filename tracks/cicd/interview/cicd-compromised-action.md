---
id: cicd-compromised-action
track: cicd
level: senior
title: A third-party action you use was compromised and its tags now point at malicious code
fromLab: cicd-pin-actions
file: .github/workflows/ci.yml
---
A popular third-party action that your workflows use as `@v4` was compromised: the attacker moved its tags to a commit that sends secrets to their server. What exposed you, what do you change, and how do you keep getting updates afterwards? Here is the `ci.yml` you pinned in the Lab.

## Key points
- Tags can be moved or deleted by anyone who gains access to the action's repo.
- Pin every action to a full-length commit SHA, verified to come from the action's repo, not a fork.
- GitHub now documents workflow dependency lockfiles, which supersede SHA pinning where adopted.
- Enforce it with the "Require actions to be pinned to a full-length commit SHA" policy.
- Dependabot updates actions, but does not raise alerts for SHA-pinned actions.
- Minimal `permissions` per job and short-lived OIDC credentials limit the blast radius.

## Model answer
`@v4` is a tag, and a tag is only a movable pointer. Whoever gets write access to the action's repository can move it to any commit, and every workflow using `@v4` runs that commit on its next run, with the job's token and any secrets the job can see.

Immediately: find every workflow that ran the action since the tags moved, treat the secrets those jobs could read as leaked and rotate them, and replace the reference.

Then I pin every third-party action to a full-length commit SHA, as in the Lab: `actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2`. A commit's contents cannot change, so the pin cannot be moved under me. I check that the SHA comes from the action's own repository, not from a fork, and I pin actions used inside composite actions too, not just in workflows. To keep it from regressing, I turn on the "Require actions to be pinned to a full-length commit SHA" policy at the org or repo level. Where it is adopted, GitHub's newer workflow dependency lockfiles supersede hand-pinning.

Pinning limits what a compromise can reach; least privilege limits what it can do. Each job gets minimal `permissions`, and cloud access goes through OIDC, so a malicious step finds a read-only token and short-lived credentials rather than long-lived keys.

## Follow-ups
### With SHA pins, how do you still get security fixes?
Dependabot version updates open PRs that move the SHA; review them. Dependabot does not raise alerts for SHA-pinned actions, so the update PRs are your signal.

### What do you lose when you pin by SHA?
actionlint's check of an action's inputs covers major-version refs like `@v4` only, so a misspelled `with:` input on a pinned action goes unflagged.

## Sources
- Asked in: https://adhdecode.com/interviews/github-actions/security-hardening-supply-chain/
- https://docs.github.com/en/actions/reference/security/secure-use#using-third-party-actions
- https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/enabling-features-for-your-repository/managing-github-actions-settings-for-a-repository
- https://docs.github.com/en/actions/reference/security/secure-use#keeping-the-actions-in-your-workflows-secure-and-up-to-date
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#permissions
- https://docs.github.com/en/actions/concepts/security/openid-connect
- https://github.com/rhysd/actionlint/blob/main/docs/checks.md#check-popular-action-inputs
- Unverified: the incident steps (find affected runs, rotate secrets) are standard practice, not traced to a primary source. That actionlint skips SHA refs comes from a local test with actionlint 1.7.12, not its docs.
