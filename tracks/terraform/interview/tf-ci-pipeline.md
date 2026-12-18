---
id: tf-ci-pipeline
track: terraform
level: senior
title: Design the Terraform pipeline with approvals
---
Design a CI/CD pipeline for a Terraform root module: what runs on a pull request, what runs on merge, and how do you make sure what was approved is what gets applied?

## Key points
- Pull request: `fmt -check -recursive`, `init -lockfile=readonly`, `validate`, tests, then `plan -input=false -out=tfplan`.
- `-detailed-exitcode` tells the pipeline whether there are changes: 0 none, 1 error, 2 changes.
- Publish `terraform show -json tfplan` for policy checks, and the readable plan for the reviewer.
- After approval, apply the saved plan: `terraform apply tfplan` runs it with no prompt and accepts no new planning options.
- The plan artifact holds configuration, state and variable values, secrets included, and must be applied from the same path with its `.terraform` directory.
- `TF_IN_AUTOMATION` and `-input=false` for non-interactive runs; one job at a time per state, with `-lock-timeout` to queue.

## Model answer
On the pull request, cheapest checks first: `terraform fmt -check -recursive`, `terraform init -input=false -lockfile=readonly` so nobody changes providers by accident, `terraform validate`, tflint and `terraform test`. Then the real plan with read-only credentials: `terraform plan -input=false -out=tfplan -detailed-exitcode`. Exit 2 means there are changes. I post the readable plan on the PR for the reviewer, and run `terraform show -json tfplan` through policy checks, for example no public buckets and no deletes of databases without a second approver.

The key idea is that the plan file is the thing being approved. After approval and merge, the apply job takes that exact artifact and runs `terraform apply tfplan`. Applying a saved plan does not re-plan and does not prompt, so what runs is what was reviewed. If state changed in between, Terraform refuses the stale plan, and the job goes back to planning. What I avoid is `apply -auto-approve` on merge, which makes a new plan nobody looked at.

The practical details: the plan file contains the configuration, the state and variable values in clear text, so it is a protected, short-lived artifact, and it must be applied from the same path with the same `.terraform` directory. Every step runs with `-input=false` and `TF_IN_AUTOMATION=1`. Each state gets one pipeline lane, so applies happen in order, with `-lock-timeout` so a second job waits instead of failing. And prod applies use a separate, stronger role than the plan job.

## Follow-ups
### Why not `apply -auto-approve` on merge?
It plans again at apply time, so it can apply something nobody reviewed, including deletes, if the code or the real world changed since the PR plan.

### Where do the policy checks run?
On the JSON plan, before approval, so a violation blocks the PR; on HCP Terraform they can run as policy sets on every run.

## Sources
- Asked in: https://arvindverma021.substack.com/p/terraform-scenario-based-interview ; https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/ ; https://www.datacamp.com/blog/terraform-interview-questions
- https://developer.hashicorp.com/terraform/cli/commands/fmt
- https://developer.hashicorp.com/terraform/cli/commands/init (`-lockfile=readonly`)
- https://developer.hashicorp.com/terraform/tutorials/automation/automate-terraform (plan artifacts, same path, `TF_IN_AUTOMATION`)
- https://developer.hashicorp.com/terraform/cli/commands/plan (`-out`, `-detailed-exitcode`, `-lock-timeout`)
- https://developer.hashicorp.com/terraform/cli/commands/show
- https://developer.hashicorp.com/terraform/cli/commands/apply (saved plans)
- https://developer.hashicorp.com/terraform/cloud-docs/policy-enforcement
