---
id: tf-stale-plan
track: terraform
level: senior
title: Approved plan, but another merge changed state first
---
A plan was approved on Monday. On Tuesday another PR merged and applied to the same state. Your pipeline now applies Monday's plan file. What happens, and how do you design for it?

## Key points
- Terraform compares the state recorded in the plan with the current state and refuses with "Saved plan is stale" if it changed.
- That refusal is the safety net; the fix is to plan again and approve again, never to bypass it.
- Serialise applies per state (one pipeline lane, locking), so plans are applied in order.
- Even writes that change nothing can bump the serial and make waiting plans stale.
- Keep the window short: plan just before apply, or plan again automatically after each merge.

## Model answer
The apply fails, and that is good. A saved plan records the state it was made from. When you apply it, Terraform checks the current state, and if it has changed since, through the other PR's apply, it refuses with "Saved plan is stale". Without that check, Monday's plan could undo Tuesday's change or act on objects that no longer look the way the plan assumed.

So the answer to the failure is to plan again against current state, have it reviewed again, and apply that. Nobody should look for a way around it.

The design question is how to make it rare. Applies to one state must be serialised: one pipeline lane per state, so changes go in one at a time. The time between plan and apply should be short: plan as part of the merge, or plan again automatically after each merge and ask for a quick re-approval only when the new plan differs. A merge queue fits this well, because it tests each change against the latest main plus the changes queued ahead of it. One more thing to watch: even runs that change nothing can write state and bump the serial, which makes waiting plans stale, so a scheduled job that writes state can cause these failures too.

## Follow-ups
### How does a merge queue help?
It builds each PR on top of the latest base branch and every PR ahead of it in the queue, and merges only if checks pass there, so the plan made in the queue matches the state it will be applied to.

### Can locking prevent this?
No. The lock stops two runs writing at the same moment; it does not keep state unchanged between a plan on Monday and an apply on Tuesday.

## Sources
- Asked in: https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/
- https://github.com/hashicorp/terraform/issues/21785 ; https://github.com/hashicorp/web-unified-docs/issues/2827 (stale saved plans)
- https://developer.hashicorp.com/terraform/language/state/locking
- https://github.com/hashicorp/terraform/issues/39330 (no-op writes bump the serial)
- https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/configuring-pull-request-merges/managing-a-merge-queue (merge groups on the latest base branch)
