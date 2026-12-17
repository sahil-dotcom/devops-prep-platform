# 02: Apply the bootstrap to the sandbox account

**What to build:** The Learner's sandbox account has the Lab role, its guardrails and the budget, proven to work.

Source: [the Terraform Track spec](../spec.md), "AWS account and bootstrap" and "Testing Decisions".

**Blocked by:** 01, 15 (the bootstrap changes in 15 must land before it is applied)

**Status:** ready-for-human (needs the Learner's admin sign-in to their AWS account)

- [ ] The Learner follows the README from ticket 01 and applies the bootstrap; a second `plan` is empty
- [ ] `.env` filled from the outputs
- [ ] IAM policy simulator, against the Lab role: an EC2 call is denied; `sqs:CreateQueue` for `tftrack-x` in another region is denied and in the Track region is allowed; `sqs:CreateQueue` for a name outside `tftrack-*` is denied; `s3:CreateBucket` outside `tftrack-*` is denied; `s3:CreateBucket` for `tftrack-state-<account>-<region>` in the Track region is allowed
- [ ] `aws sts assume-role` into the Lab role from the Learner's profile works, and `get-caller-identity` with the result shows the sandbox account
- [ ] The budget and its action show in the Billing console

## Comments

**2026-12-17, Claude:** spec change, see ticket 15 and the spec's "State" section: the bootstrap creates no state bucket; Labs use local state saved with the Attempt; only `tf-remote-backend`, `tf-stale-lock` and `tf-secret-leak` use a bucket the Learner creates and deletes from the Terraform Track page.
