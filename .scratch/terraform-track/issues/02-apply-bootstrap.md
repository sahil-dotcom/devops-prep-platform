# 02: Apply the bootstrap to the sandbox account

**What to build:** The Learner's sandbox account has the Lab role, its guardrails, the state bucket and the budget, proven to work.

Source: [the Terraform Track spec](../spec.md), "AWS account and bootstrap" and "Testing Decisions".

**Blocked by:** 01

**Status:** ready-for-human (needs the Learner's admin sign-in to their AWS account)

- [ ] The Learner follows the README from ticket 01 and applies the bootstrap; a second `plan` is empty
- [ ] `.env` filled from the outputs
- [ ] IAM policy simulator, against the Lab role: an EC2 call is denied; `sqs:CreateQueue` for `tftrack-x` in another region is denied and in the Track region is allowed; `sqs:CreateQueue` for a name outside `tftrack-*` is denied; `s3:CreateBucket` outside `tftrack-*` is denied; `s3:DeleteBucket` on the state bucket is denied
- [ ] `aws sts assume-role` into the Lab role from the Learner's profile works, and `get-caller-identity` with the result shows the sandbox account
- [ ] The budget and its action show in the Billing console
