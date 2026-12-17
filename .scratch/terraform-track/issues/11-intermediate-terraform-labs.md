# 11: Intermediate Terraform Labs

**What to build:** The Learner can do the four Intermediate Labs from the syllabus, each verified by self-test.

Source: [the Terraform Track spec](../spec.md), syllabus; research Part 3, L4 to L7.

**Blocked by:** 07

**Status:** ready-for-agent

- [ ] `tf-import-bucket` (lab): the bucket, made by `setup.sh` with the AWS CLI and both tags, is in state through an `import` block, not recreated; business tags unchanged; empty plan
- [ ] `tf-count-to-for-each` (lab): `q["orders"]` and `q["refunds"]` in state; the original queues survive (same `CreatedTimestamp`); payments gone; empty plan
- [ ] `tf-drift` (break-and-fix): drift is an SQS retention change plus S3 tags; code and AWS agree; tags restored; empty plan
- [ ] `tf-remote-backend` (lab): starts on local state on purpose; remote state holds both resources with the original lineage; local state gone; empty plan. Teardown also handles the case where the Learner never migrated
- [ ] DynamoDB, where used, pinned to `PROVISIONED` 1/1
- [ ] Each has instructions, ordered hints, a Solution folder, `solution.md` and `teardown.sh`, and passes self-test including step 7

## Comments

**2026-12-17, Claude:** spec change, see ticket 15 and the spec's "State" section: the bootstrap creates no state bucket; Labs use local state saved with the Attempt; only `tf-remote-backend`, `tf-stale-lock` and `tf-secret-leak` use a bucket the Learner creates and deletes from the Terraform Track page. `tf-remote-backend` sets `stateBucket: true`.
