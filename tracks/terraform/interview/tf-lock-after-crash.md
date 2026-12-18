---
id: tf-lock-after-crash
track: terraform
level: senior
title: Error acquiring the state lock after a CI runner died
fromLab: tf-stale-lock
file: main.tf
---
A CI runner was killed mid-apply. Every run now fails with "Error acquiring the state lock". What do you check before touching the lock, and how do you clear it? Your `main.tf` from the stale-lock Lab, where you finished the dead runner's work, is shown alongside.

## Key points
- The error prints the lock info, including the lock ID, which `force-unlock` needs.
- Prove the holder is dead (no running job, no process) before unlocking; unlocking a live lock allows two writers and can corrupt state.
- `terraform force-unlock LOCK_ID` releases the lock and does not change infrastructure.
- A killed apply may have created real objects not yet in state: back up with `state pull`, then `plan` and reconcile, importing orphans.
- With S3 native locking the lock is the `<key>.tflock` object; with legacy DynamoDB locking it is a table item.
- Fix the cause: one job at a time per state, and `-lock-timeout` so queued jobs wait.

## Model answer
The lock is doing its job: the runner took it, was killed, and never released it. Before touching it I read the error. Terraform prints the lock info: the ID, the path, who took it, the operation and when. Then I prove the holder is really gone: the CI job is cancelled or finished, the runner is terminated, nobody is running Terraform by hand against this state. If someone is still applying and I unlock, two writers write the same state.

Once I am sure, `terraform force-unlock <ID>`. It only removes the lock; it does not touch any infrastructure. With S3 native locking that is deleting the `terraform.tfstate.tflock` object next to the state, which is also what you would see if you looked in the bucket.

The lock is the easy part. A run killed mid-apply may have created things it never wrote to state. So I back up first with `terraform state pull`, then run `plan` and read it carefully. In the Lab, the runner had created the dead-letter queue but died before writing state, so the plan wanted to create it again, and an apply would fail with `QueueAlreadyExists`. The fix was an `import` block for the existing queue, by its URL, and then applying the rest of the runner's unfinished change, until the plan was empty. Finally the cause: the pipeline should allow one job at a time per state, and use `-lock-timeout` so a queued job waits instead of failing.

## Follow-ups
### Why not just add `-lock=false` to get unblocked?
It skips locking for that run only; the stale lock is still there, and if anyone else runs at the same time, two writers can corrupt state. The docs call it dangerous.

### What if the runner was only paused, not dead?
Then do not unlock: wait for it or stop it properly. A paused process can resume and write state after you have started another run.

## Sources
- Asked in: https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/ ; https://arvindverma021.substack.com/p/terraform-scenario-based-interview ; https://discuss.hashicorp.com/t/macos-error-error-acquiring-the-state-lock/37381 ; https://github.com/rohitg00/devops-interview-questions/pull/9
- https://developer.hashicorp.com/terraform/language/state/locking (lock info, ID, risk of unlocking a live lock)
- https://developer.hashicorp.com/terraform/cli/commands/force-unlock
- https://developer.hashicorp.com/terraform/cli/commands/state/pull
- https://developer.hashicorp.com/terraform/language/import
- https://developer.hashicorp.com/terraform/language/backend/s3 (`.tflock`, DynamoDB)
- https://developer.hashicorp.com/terraform/cli/commands/plan (`-lock-timeout`, `-lock=false`)
