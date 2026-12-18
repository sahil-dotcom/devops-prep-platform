---
id: tf-module-versioning
track: terraform
level: intermediate
title: Roll out a breaking change to a shared module
---
Twenty teams use your internal VPC module. You need to rename a resource inside it and add a required variable. How do you design, version and release it?

## Key points
- Consumers pin: registry modules with `version`, Git sources with `?ref=` set to a tag or commit.
- Modules are not in the lock file, so without an exact pin `init` can pick up a newer version.
- Ship the rename with a `moved` block inside the module, and keep it: removing it breaks consumers who skip a version.
- Modules declare minimum provider versions (`>=`) and leave provider configuration to the root module.
- A new required variable is a breaking change, so a new major version; add `validation` and `terraform test` runs to catch misuse.
- 1.15 added `deprecated` on variables and outputs, which warns callers before something is removed.

## Model answer
This is a breaking change, so it is a new major version, and the design goal is that upgrading is boring for the twenty teams.

The rename goes in with a `moved` block inside the module, from the old resource address to the new one. A consumer who upgrades then sees a move in their plan, not a destroy and create of part of their VPC. That block stays in the module for good: a team that jumps from v2 to v5 later still needs it. The new required variable is what makes it a major version, because every caller must change their code. I give it a `validation` block so bad values fail clearly, and if I can, I first release a minor version with the variable optional and a `deprecated` message on whatever it replaces, so teams get a warning before the break.

Releasing: tag it, write the upgrade notes, and test it with `terraform test` before the tag. Consumers pin exactly, `version = "3.0.0"` from a registry or `?ref=v3.0.0` on a Git source, because modules are not in the lock file and a loose pin silently upgrades. The module itself declares only minimum provider versions and no provider blocks, so each root controls its providers. Then teams upgrade one at a time, each reading their own plan.

## Follow-ups
### What should consumers run after changing `source` or `version`?
`terraform init`, or `terraform init -upgrade`, to download the new module version before planning.

### Why should a shared module not contain provider blocks?
A module called by other modules must not contain `provider` blocks. A module with its own provider configuration cannot be used with `count`, `for_each` or `depends_on`, and removing it would remove its resources and the provider that must destroy them at the same time.

## Sources
- Asked in: https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/ ; https://github.com/bregman-arie/devops-exercises/blob/master/topics/terraform/README.md
- https://developer.hashicorp.com/terraform/language/modules/sources (`version`, `?ref=`)
- https://developer.hashicorp.com/terraform/language/files/dependency-lock (modules not locked)
- https://developer.hashicorp.com/terraform/language/modules/develop/refactoring (`moved` in modules, keep it)
- https://developer.hashicorp.com/terraform/language/providers/requirements (minimum versions in modules)
- https://developer.hashicorp.com/terraform/language/expressions/custom-conditions (`validation`)
- https://developer.hashicorp.com/terraform/language/tests
- https://github.com/hashicorp/terraform/blob/v1.15/CHANGELOG.md (`deprecated`)
- https://developer.hashicorp.com/terraform/cli/commands/init
- https://developer.hashicorp.com/terraform/language/modules/develop/providers (no provider blocks in shared modules)
