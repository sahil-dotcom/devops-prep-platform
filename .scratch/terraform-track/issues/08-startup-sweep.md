# 08: Startup sweep of orphaned AWS resources

**What to build:** At startup, anything tagged for the Track whose Attempt is not Active is deleted, including leftovers from a crash or a deleted progress file.

Source: [the Terraform Track spec](../spec.md), "Lab folder and script contract" (startup sweep), story 12.

**Blocked by:** 05

**Status:** ready-for-agent

- [ ] `tracks/terraform/sweep.sh` runs in a Terraform sandbox with fresh credentials. It gets the Active AttemptIds as input
- [ ] It calls `GetResources` for `Track=terraform` and deletes every resource whose `AttemptId` is not Active: S3 buckets (with all object versions), SQS queues, SNS topics, SSM parameters, DynamoDB tables. It also removes the matching `attempts/<AttemptId>/` state keys, with all versions
- [ ] It only considers resources that carry an `AttemptId` tag. The bootstrap's resources are tagged `Project = tftrack-bootstrap` and must never match (ticket 01)
- [ ] It runs at startup only when the Track has Labs and credentials are configured; a failure is logged and does not stop the app
- [ ] It logs every deletion, and a summary line
- [ ] Tests: the backend passes exactly the Active AttemptIds, and it skips the sweep without credentials (fake AssumeRole; no AWS)
- [ ] By hand after ticket 06: start `tf-first-bucket`, apply, delete the SQLite file, restart; the bucket and its state key are gone
