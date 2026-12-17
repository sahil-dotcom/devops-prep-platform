---
id: cicd-required-scan
track: cicd
level: senior
title: Security wants a scan that every repo must pass and teams cannot remove
---
Security wants a scan to run on every pull request in all 50 of the organization's repositories. A PR must not merge unless the scan passes, and no team should be able to switch it off by editing its own workflows. How do you set that up?

## Key points
- Org or enterprise rulesets: "Require workflows to pass before merging", naming a source repo and workflow.
- The required workflow must listen on `pull_request`, `pull_request_target` or `merge_group`; `branches`, `paths` and `types` filters are ignored.
- The workflow's visibility must match the target repos (public, internal, private).
- The rule blocks direct pushes, because ruleset workflows run only for pull requests and the merge queue; do not put it in a ruleset that targets all branches.
- Protect workflow files with CODEOWNERS and run OpenSSF Scorecards.

## Model answer
A workflow in each repo will not do: a team can delete it or change it. I put the scan in one central repository owned by security and enforce it with an organization ruleset (or an enterprise one) using "Require workflows to pass before merging", naming that repo and workflow file. The ruleset targets the repos and branches that matter, such as each repo's default branch. Teams cannot remove it, because it lives outside their repos and the ruleset sits above their repo settings.

The workflow has to fit the rule. It must trigger on `pull_request`, `pull_request_target` or `merge_group`, and any `branches`, `paths` or `types` filters on those are ignored, so it runs on every PR the ruleset covers. If repos use a merge queue it needs `merge_group` as well, or the check never reports in the queue. Its repository's visibility must also match the target repos: a private source repo cannot serve public repos.

Know the side effect: ruleset workflows run only as part of pull requests and the merge queue, so the rule blocks direct pushes to the branches it covers. That is fine for protected branches, but it is why I would not put it in a ruleset that targets all branches; feature branches would become unpushable.

Around it: CODEOWNERS on `.github/workflows/` in each repo so workflow changes need review from the platform team, and OpenSSF Scorecards to flag risky workflow patterns across the org.

## Follow-ups
### Why do some repos never report the required check in the merge queue?
The required workflow lacks a `merge_group` trigger, so it never runs for queued merges.

### Why not just make each repo's own scan job a required status check?
A team can rename or edit that job in its own workflow file, so the check can be weakened or faked by the people it is meant to control.

## Sources
- Asked in: https://adhdecode.com/interviews/github-actions/security-hardening-supply-chain/
- https://docs.github.com/en/enterprise-cloud@latest/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/available-rules-for-rulesets#require-workflows-to-pass-before-merging
- https://docs.github.com/en/enterprise-cloud@latest/pull-requests/how-tos/merge-and-close-pull-requests/troubleshooting-required-status-checks#handling-skipped-but-required-checks
- https://docs.github.com/en/actions/reference/security/secure-use#using-codeowners-to-monitor-changes
- https://docs.github.com/en/actions/reference/security/secure-use#using-openssf-scorecards-to-secure-workflow-dependencies
- Unverified: the second Follow-up (a repo's own required check can be edited by its team) is reasoning, not traced to a primary source.
