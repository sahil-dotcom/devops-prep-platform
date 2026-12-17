---
id: cicd-standardise-workflows
track: cicd
level: senior
title: 50 services have near-identical workflows and a security fix took 8 hours. Standardise them
fromLab: cicd-reusable-inputs
file: .github/workflows/python-ci.yml
---
Your organization has 50 services, each with its own copy of a near-identical CI workflow. A security fix had to be applied to all 50 by hand and took 8 hours. Here is the reusable workflow you extracted in the Lab. How do you standardise the pipelines across the organization so this does not happen again?

## Key points
- Central reusable workflows are called as `{owner}/{repo}/.github/workflows/x.yml@{ref}`, the ref being a SHA, tag or branch.
- Private callee repos must allow access; a public caller can only use public reusable workflows.
- Typed `inputs`, declared `secrets` (or `secrets: inherit` within one org or enterprise) and `outputs` form the contract.
- Limits: ten levels of nesting and 50 unique reusable workflows per workflow file.
- Org rulesets can "Require workflows to pass before merging", so a central workflow runs on every repo.
- The "require full-length commit SHA" policy still lets reusable workflows be referenced by tag.

## Model answer
I move the shared pipeline into one central repository as a reusable workflow, like `python-ci.yml` here: it starts on `workflow_call` and takes typed inputs such as `python-version` and `run-lint`. Each service's `ci.yml` shrinks to a single job with `uses: my-org/ci-workflows/.github/workflows/python-ci.yml@v1` and a `with:` map. A fix then goes into one file, gets released under a tag, and reaches every service.

The callee's interface is a contract: typed `inputs`, declared `secrets` and `outputs`. I declare each secret the callee needs rather than defaulting to `secrets: inherit`, which only works inside one org or enterprise and hands over every secret. If the central repo is private, its Actions settings must allow access from the org's other repos; a public caller can only use public reusable workflows.

Callers pin a ref: a release tag like `@v1`, or a SHA for repos that need full immutability. The org's "require full-length commit SHA" policy for actions still lets reusable workflows be referenced by tag, so tags stay an option. Mind the limits: ten levels of nesting and at most 50 unique reusable workflows per workflow file.

Reusable workflows only help where teams call them. For the parts that must run everywhere, such as a security scan, an organization ruleset with "Require workflows to pass before merging" runs a central workflow on every repo's pull requests whether the repo calls it or not.

## Follow-ups
### How do teams opt in to new versions gradually?
Callers pin a major tag or a SHA. Publish new versions under new tags and let Dependabot raise update PRs in each service repo.

### When would you choose a composite action instead?
When you share a sequence of steps inside a job, such as setup and caching. A reusable workflow shares whole jobs, with their runners, permissions and environments.

## Sources
- Asked in: https://adhdecode.com/interviews/github-actions/reusable-workflows-composition/
- Asked in: https://adhdecode.com/interviews/github-actions/monorepo-path-filtering/
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_iduses
- https://docs.github.com/en/actions/reference/workflows-and-actions/reusable-workflows#limitations-of-reusable-workflows
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#onworkflow_callinputs
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idsecretsinherit
- https://docs.github.com/en/enterprise-cloud@latest/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/available-rules-for-rulesets#require-workflows-to-pass-before-merging
- https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/enabling-features-for-your-repository/managing-github-actions-settings-for-a-repository
- https://docs.github.com/en/actions/reference/security/secure-use#keeping-the-actions-in-your-workflows-secure-and-up-to-date
- Unverified: Dependabot support for reusable workflow refs was not checked in the research.
