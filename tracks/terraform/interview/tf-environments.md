---
id: tf-environments
track: terraform
level: intermediate
title: Workspaces or a directory per environment?
---
You manage dev, staging and prod for one service. A colleague wants one directory with three CLI workspaces. What do you recommend?

## Key points
- Workspaces are separate states for one configuration and one backend.
- HashiCorp says workspaces are not appropriate for system decomposition or deployments that need separate credentials and access controls.
- The recommended pattern is shared modules plus a separate root configuration per deployment, each with its own backend settings and a few `module` blocks.
- Workspaces suit short-lived parallel copies, such as testing a feature branch.
- With workspaces the current environment is not visible in the code (`terraform.workspace`), so applying to the wrong one is easy.

## Model answer
I would use a directory per environment, not workspaces. CLI workspaces give one configuration several states in the same backend. That means dev and prod share the same backend, the same credentials to reach it, and the same code at the same version, with only `terraform.workspace` to tell them apart. HashiCorp's own docs say workspaces are not appropriate when deployments need separate credentials and access controls, and prod nearly always does.

Instead: put the real infrastructure in shared modules, and give each environment a small root configuration, `envs/dev`, `envs/staging`, `envs/prod`, holding its backend settings, its provider configuration and a few `module` blocks with that environment's inputs. Each root can use a different account, role and state bucket, and can pin a different module version, so a change goes to dev first and is promoted to prod by changing a version.

The other problem with workspaces is human: the environment is selected by state on your machine, not visible in the code or the diff, so `terraform apply` in the wrong workspace is easy. Workspaces are still useful for what they are good at: a short-lived copy of one environment, such as a feature-branch stack that gets destroyed afterwards.

## Follow-ups
### Can you delete a workspace that still tracks resources?
Only with `-force`, and then those resources are left running with no state that manages them.

### Doesn't HashiCorp also suggest workspaces in automation?
The automation tutorial does suggest one backend with workspaces where possible; the workspace docs still rule them out where environments need separate credentials, so choose by access control.

## Sources
- Asked in: https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/ ; https://arvindverma021.substack.com/p/terraform-scenario-based-interview ; https://github.com/bregman-arie/devops-exercises/blob/master/topics/terraform/README.md
- https://developer.hashicorp.com/terraform/language/state/workspaces (what workspaces are, not for separate credentials, `terraform.workspace`)
- https://developer.hashicorp.com/terraform/cli/workspaces (separate root configurations, short-lived copies)
- https://developer.hashicorp.com/terraform/cli/commands/workspace/delete
- https://developer.hashicorp.com/terraform/tutorials/automation/automate-terraform
