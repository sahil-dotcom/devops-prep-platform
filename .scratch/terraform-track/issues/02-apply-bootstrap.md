# 02: Apply the bootstrap to the sandbox account

**What to build:** The Learner's sandbox account has the Lab role, its guardrails and the budget, proven to work.

Source: [the Terraform Track spec](../spec.md), "AWS account and bootstrap" and "Testing Decisions".

**Blocked by:** 01, 15 (the bootstrap changes in 15 must land before it is applied)

**Status:** done

- [x] The Learner follows the README from ticket 01 and applies the bootstrap; a second `plan` is empty
- [x] `.env` filled from the outputs
- [x] IAM policy simulator, against the Lab role: an EC2 call is denied; `sqs:CreateQueue` for `tftrack-x` in another region is denied and in the Track region is allowed; `sqs:CreateQueue` for a name outside `tftrack-*` is denied; `s3:CreateBucket` outside `tftrack-*` is denied; `s3:CreateBucket` for `tftrack-state-<account>-<region>` in the Track region is allowed
- [x] `aws sts assume-role` into the Lab role from the Learner's profile works, and `get-caller-identity` with the result shows the sandbox account
- [x] The budget and its action show in the Billing console

## Comments

**2026-12-17, Claude:** spec change, see ticket 15 and the spec's "State" section: the bootstrap creates no state bucket; Labs use local state saved with the Attempt; only `tf-remote-backend`, `tf-stale-lock` and `tf-secret-leak` use a bucket the Learner creates and deletes from the Terraform Track page.

**2026-12-17, Claude:** applied with the Learner's go-ahead, signed in through IAM Identity Center (permission set `AdministratorAccess`, Identity Center in ap-south-1, Track region us-east-1), account 111122223333. 9 resources created; a second `plan -detailed-exitcode` exits 0. `.env` filled from `output -raw env` with `AWS_PROFILE=tftrack-admin`. Simulator against `tftrack-lab`: `ec2:RunInstances` implicitDeny; `sqs:CreateQueue` `tftrack-x` in eu-west-1 explicitDeny, in us-east-1 allowed; `other-x` implicitDeny; `s3:CreateBucket` outside `tftrack-*` implicitDeny; `tftrack-state-111122223333-us-east-1` CreateBucket and PutBucketTagging allowed; `tag:GetResources` allowed. `assume-role` then `get-caller-identity` shows `assumed-role/tftrack-lab` in 111122223333. Budget `tftrack-lab` USD 5 monthly, its action APPLY_IAM_POLICY, AUTOMATIC at 100%, in STANDBY; checked through the Budgets API, not the console. Access Analyzer `validate-policy` on the `tftrack-lab` policy: no findings. The optional SCP does not apply: this account is its organization's management account.
