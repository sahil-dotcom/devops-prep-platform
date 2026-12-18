---
id: tf-count-vs-for-each
track: terraform
level: beginner
title: Three buckets with count, and you remove the middle one
fromLab: tf-count-to-for-each
file: main.tf
---
`aws_s3_bucket.b` uses `count = length(var.names)` with `["logs", "assets", "backups"]`. You remove `"assets"`. What does the plan show, and how would you write it instead? Your `main.tf` from the zero-destroy refactor Lab is shown alongside.

## Key points
- `count` instances are addressed by integer index from 0: `b[0]`, `b[1]`, `b[2]`.
- Removing a middle element shifts later elements to lower indexes, so the plan changes or replaces `b[1]` and destroys `b[2]`.
- `for_each` takes a map or a set of strings and addresses instances by key (`b["logs"]`), so removing a key affects only that instance.
- Use `for_each` when instances need distinct values; `count` for identical copies or an on/off toggle (`count = var.enabled ? 1 : 0`).
- `for_each` keys must be known at plan time and cannot be sensitive.

## Model answer
With `count`, instances are identified by position: `b[0]` is logs, `b[1]` is assets, `b[2]` is backups. Remove "assets" and the list has two elements, so `b[1]` is now meant to be "backups" and `b[2]` no longer exists. Terraform plans exactly that: change `b[1]` from assets to backups, and destroy `b[2]` because its index is out of range. For a bucket, a new name forces replacement, so the plan destroys the assets bucket and the backups bucket and creates a new backups bucket. That is the opposite of what anyone wanted: only assets should go.

I would write it with `for_each = toset(var.names)` and `bucket = each.key`. Instances are then `b["logs"]`, `b["assets"]` and `b["backups"]`, and removing "assets" removes only `b["assets"]`. The others keep their addresses.

The rule I use: `count` for identical copies or a 0-or-1 toggle, `for_each` whenever each instance has its own identity. `for_each` keys must be known at plan time, so I key on names from configuration, not on IDs that only exist after apply, and they cannot be sensitive values.

## Follow-ups
### You already have `count` in production. How do you switch without recreating?
Add a `moved` block per instance, such as `moved { from = aws_s3_bucket.b[0]  to = aws_s3_bucket.b["logs"] }`. The plan then shows moves and no destroys.

### Why can a list not be used directly with `for_each`?
A list has positions, which is exactly the problem; `for_each` needs a map or a set of strings, so wrap a list in `toset()`.

## Sources
- Asked in: https://www.datacamp.com/blog/terraform-interview-questions ; https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/ ; https://github.com/rohitg00/devops-interview-questions/pull/9 ; https://github.com/bregman-arie/devops-exercises/blob/master/topics/terraform/README.md
- https://developer.hashicorp.com/terraform/language/meta-arguments/count (index addressing, when to use count; the shift was also checked with Terraform 1.17.3: `b[1]` updated, `b[2]` destroyed "because index [2] is out of range for count")
- https://developer.hashicorp.com/terraform/language/meta-arguments/for_each (map or set, keys known at plan time, not sensitive)
- https://developer.hashicorp.com/terraform/language/modules/develop/refactoring (`moved`)
