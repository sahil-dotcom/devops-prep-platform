---
id: tf-opentofu
track: terraform
level: senior
title: Should we move to OpenTofu?
---
Your company asks you to evaluate moving from Terraform to OpenTofu. What differs that matters, and how do you run the evaluation?

## Key points
- Terraform 1.6.0 and later is under the Business Source License 1.1 (changing to MPL 2.0 after four years; licensor IBM); OpenTofu is under MPL 2.0.
- OpenTofu-only features: client-side state and plan encryption (1.7), `-exclude` (1.9) and provider `for_each` (1.9).
- Both have `removed` blocks and `for_each` on import blocks (1.7 in each).
- Terraform has added features since the fork, such as ephemeral values and write-only arguments (1.10, 1.11), `terraform query` and actions (1.14) and Terraform Policy (1.17); check OpenTofu's release notes for each one you rely on.
- Evaluate on a copy: the same code must plan with no changes under both tools, with your providers and modules.

## Model answer
I would start with why the question is being asked, because the answer is mostly about licence and features, not syntax. From 1.6.0, Terraform is under the Business Source License 1.1, which turns into MPL 2.0 after four years, with IBM as licensor now. For most companies using it to manage their own infrastructure that is fine; it matters if you build a product that competes with HashiCorp's. OpenTofu is the fork under the MPL 2.0 open-source licence.

Then the features we use. OpenTofu has things Terraform lacks: client-side encryption of state and plan files, `-exclude` as the opposite of `-target`, and `for_each` on provider blocks. Terraform has added things since the fork that we might depend on: ephemeral values and write-only arguments for secrets, `terraform query` and actions, Terraform Policy, and HCP Terraform integration. For each feature we rely on, I would check OpenTofu's current release notes rather than assume either way. Both share the features from before and around the fork, such as `removed` blocks and `for_each` imports.

The evaluation itself is practical. Take a copy of a real root module and its state, run `tofu init` and `tofu plan`, and expect no changes. Check that every provider and module we use installs from OpenTofu's registry and that the lock file works. Run our pipeline, linters and tests against it. Then decide per state, starting with something low-risk, and keep a way back.

## Follow-ups
### Can you switch back after enabling OpenTofu state encryption?
Only after migrating back to unencrypted state, by configuring the `unencrypted` method with the old method as a fallback and applying, before Terraform can read it.

### Does the licence affect your own Terraform code?
No. The licence covers the Terraform tool itself; your configuration, modules and state are yours.

## Sources
- Asked in: https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/ ; https://www.datacamp.com/blog/terraform-interview-questions
- https://github.com/hashicorp/terraform/blob/main/LICENSE (BUSL 1.1)
- https://raw.githubusercontent.com/opentofu/opentofu/main/LICENSE (MPL 2.0)
- https://opentofu.org/docs/language/state/encryption/ (state and plan encryption, `unencrypted` fallback)
- https://opentofu.org/docs/v1.9/cli/commands/plan/ (`-exclude`)
- https://opentofu.org/blog/opentofu-1-9-0/ (provider `for_each`)
- https://opentofu.org/docs/v1.7/intro/whats-new/ ; https://github.com/hashicorp/terraform/blob/v1.7/CHANGELOG.md (`removed`, `for_each` imports)
- https://github.com/hashicorp/terraform/blob/v1.14/CHANGELOG.md ; https://github.com/hashicorp/terraform/blob/v1.17/CHANGELOG.md
