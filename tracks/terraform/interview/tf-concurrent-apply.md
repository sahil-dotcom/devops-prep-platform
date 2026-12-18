---
id: tf-concurrent-apply
track: terraform
level: intermediate
title: Two engineers run terraform apply at the same time
---
Two engineers run `terraform apply` against the same S3-backed state within seconds of each other. What happens, and what guarantees it?

## Key points
- With a locking backend, Terraform locks state for every operation that could write it; if it cannot get the lock, it stops.
- `-lock-timeout=DURATION` makes the second run wait and retry instead of failing at once (default `0s`).
- S3 backend: `use_lockfile = true` writes a `<key>.tflock` object next to the state; native S3 locking came in 1.10 and is GA in 1.11.
- DynamoDB locking (`dynamodb_table`) is deprecated and will be removed in a future minor version; both can be set together while migrating.
- `-lock=false` is dangerous if others might run commands at the same time.
- The lock stops simultaneous writes, not a stale reviewed plan; applying a saved plan checks separately that state has not changed.

## Model answer
If the backend has locking configured, the first `apply` takes the lock before it reads state, and the second one fails straight away with "Error acquiring the state lock", printing who holds it, when it was taken and the lock ID. Nothing is written twice. If the second engineer had passed `-lock-timeout=5m`, their run would wait and retry until the first one released the lock, then plan against the new state.

On S3 today the lock is `use_lockfile = true`: Terraform writes `terraform.tfstate.tflock` next to the state using S3 conditional writes, so only one writer can create it. That arrived in 1.10 and has been GA since 1.11. The older way, a DynamoDB table in `dynamodb_table`, is deprecated; during a migration you can set both, then remove the table. Without any locking configured, both applies would run, both would write state, and the last write would win, leaving state that no longer matches what was built.

Two limits to know. `-lock=false` turns this protection off for one run and should never be the way to get unblocked. And the lock only serialises runs; it does not make a plan reviewed on Monday still correct on Tuesday. Terraform checks that separately when applying a saved plan, and refuses if state changed since.

## Follow-ups
### What IAM permissions does the S3 lock need?
`s3:GetObject`, `s3:PutObject` and `s3:DeleteObject` on the `.tflock` object, in addition to the permissions on the state object itself.

### Does `terraform plan` take the lock too?
Yes, by default, because it refreshes and could write state; `-lock=false` on a plan is still discouraged when others are running.

## Sources
- Asked in: https://www.datacamp.com/blog/terraform-interview-questions ; https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/ ; https://github.com/bregman-arie/devops-exercises/blob/master/topics/terraform/README.md ; https://discuss.hashicorp.com/t/state-locking-rigth-way-to-use-it/24642
- https://developer.hashicorp.com/terraform/language/state/locking
- https://developer.hashicorp.com/terraform/cli/commands/plan (`-lock-timeout`, `-lock=false`)
- https://developer.hashicorp.com/terraform/language/backend/s3 (`use_lockfile`, DynamoDB deprecation, permissions)
- https://github.com/hashicorp/terraform/blob/v1.11/CHANGELOG.md
- https://github.com/hashicorp/terraform/issues/21785 (stale saved plans are refused)
