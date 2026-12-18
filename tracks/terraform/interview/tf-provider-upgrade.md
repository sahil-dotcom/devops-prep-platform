---
id: tf-provider-upgrade
track: terraform
level: senior
title: After a major provider upgrade the plan changes dozens of resources
---
You bump the AWS provider from 5.x to 6.x and the plan wants to change or replace dozens of resources. How do you handle the upgrade?

## Key points
- Upgrade on a branch: change the root `~>` constraint, `terraform init -upgrade`, review the `.terraform.lock.hcl` diff.
- Read the provider's version 6 upgrade guide for removed and renamed arguments and resources.
- Treat every replace in the plan as a bug to explain; fix it with argument changes or `moved` (cross-type where the provider supports it, 1.8), not a blind apply.
- Apply environment by environment, dev first.
- Lock again for every platform the team uses with `providers lock -platform=...`.
- CI uses `init -lockfile=readonly`, so nobody upgrades by accident.

## Model answer
A major version is allowed to break things, so the upgrade is a project, not a version bump. First I get to the latest 5.x and make sure the plan is clean there, so I am only looking at changes caused by 6.0. Then on a branch I change the root constraint to `~> 6.0`, run `terraform init -upgrade`, and review the lock-file diff.

Then I read the AWS provider's version 6 upgrade guide alongside the plan. It lists the arguments and resources that were removed or renamed, and new behaviour such as the `region` argument on most resources. I go through the plan resource by resource. An in-place change of a default I can usually accept or pin in code. Every replacement is a bug until I can explain it: usually a renamed or restructured argument that I need to update in the code, sometimes a resource type that was renamed, where a `moved` block between types works if the provider supports it. The goal is a plan with no replacements I did not choose.

Rollout is per environment, dev, then staging, then prod, each with its own reviewed plan. Before merging I run `terraform providers lock` for every platform we use, so Macs and Linux CI agree, and CI keeps using `init -lockfile=readonly`, so the only way the provider changes is a reviewed lock-file diff like this one.

## Follow-ups
### A teammate deletes the lock file to fix a checksum error. Problem?
Yes. It throws away the reviewed versions and hashes, and the next `init` can pick a different version. Run `terraform providers lock` for the missing platform instead.

### Why upgrade to the latest 5.x first?
So deprecation warnings show what will break, and the 6.0 plan only contains changes caused by the major version.

## Sources
- Asked in: https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/ ; https://discuss.hashicorp.com/t/provider-lock-hash-list-value-changed/53415
- https://developer.hashicorp.com/terraform/language/providers/requirements
- https://developer.hashicorp.com/terraform/language/files/dependency-lock
- https://raw.githubusercontent.com/hashicorp/terraform-provider-aws/main/website/docs/guides/version-6-upgrade.html.markdown (upgrade to the latest 5.x first, removed arguments and resources, `region`)
- https://github.com/hashicorp/terraform/blob/v1.8/CHANGELOG.md (cross-type `moved`)
- https://developer.hashicorp.com/terraform/cli/commands/providers/lock
- https://developer.hashicorp.com/terraform/cli/commands/init (`-upgrade`, `-lockfile=readonly`)
