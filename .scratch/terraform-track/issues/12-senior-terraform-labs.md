# 12: Senior Terraform Labs

**What to build:** The Learner can do the five Senior Labs from the syllabus, each verified by self-test.

Source: [the Terraform Track spec](../spec.md), syllabus; research Part 3, L8 to L12.

**Blocked by:** 07

**Status:** ready-for-agent

- [ ] `tf-removed-handoff` (lab): bucket and object still exist; bucket not in state; queue untouched; empty plan. Teardown deletes the handed-off bucket by tag
- [ ] `tf-lifecycle-protect` (lab): a destroy plan is rejected because of the table; a rename plans create, then delete, for the queue. Teardown removes the protected table by tag
- [ ] `tf-stale-lock` (break-and-fix): setup makes a real stale lock by killing `terraform console`; no lock object at the end; both queues in state; the original DLQ kept; empty plan
- [ ] `tf-secret-leak` (break-and-fix): SSM SecureString with the AWS managed key, never Secrets Manager; the rotated value appears nowhere in state or outputs; empty plan. Teardown deletes every version of the state object
- [ ] `tf-write-a-test` (lab): tests pass, include each kind of run, fail when the module is broken, and leave nothing behind
- [ ] Settle **[unverified]**: whether `terraform console` holds the S3 lock (else change L10's setup), and whether `terraform test` passes the `TF_AWS_DEFAULT_TAGS_*` variables through (else tag in the test config)
- [ ] Each has instructions, ordered hints, a Solution folder, `solution.md` and `teardown.sh`, and passes self-test including step 7

## Comments

**2026-12-17, Claude:** spec change, see ticket 15 and the spec's "State" section: the bootstrap creates no state bucket; Labs use local state saved with the Attempt; only `tf-remote-backend`, `tf-stale-lock` and `tf-secret-leak` use a bucket the Learner creates and deletes from the Terraform Track page. `tf-stale-lock` and `tf-secret-leak` set `stateBucket: true` and ship `backend.tf`.
