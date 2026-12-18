---
id: tf-lifecycle
track: terraform
level: intermediate
title: Protect the database and replace the certificate with no outage
fromLab: tf-lifecycle-protect
file: main.tf
---
You manage a production database and a TLS certificate used by a load balancer. Which `lifecycle` settings would you use for each, and what are their limits? Your `main.tf` from the lifecycle Lab, with a protected table and a queue replaced without a gap, is shown alongside.

## Key points
- `prevent_destroy = true` rejects any plan that destroys the object, but does not stop a destroy if you remove the resource block.
- `create_before_destroy` builds the replacement first (a certificate, a launch template); it also applies to resources it depends on.
- `ignore_changes` is for attributes another system manages, such as an autoscaler's desired count.
- `replace_triggered_by` forces replacement when a referenced resource changes; plain values go through `terraform_data`.
- `precondition` and `postcondition` (1.2+) assert assumptions, for example that an AMI has the right architecture.
- `lifecycle { destroy = false }` on a resource (1.16) removes it from state instead of destroying it.

## Model answer
For the database, `prevent_destroy = true`. Any plan that would destroy it, including a replacement forced by an attribute change and a `terraform destroy`, fails with an error naming the resource. In the Lab, `plan -destroy` failed with "Resource aws_dynamodb_table.orders has lifecycle.prevent_destroy set, but the plan calls for this resource to be destroyed". Its limit is that it lives in the resource block: delete the block, or the whole module call, and the setting goes with it, so Terraform destroys the database anyway. So I also use the provider's own protection, such as deletion protection on the database, and a pipeline check that blocks deletes of stateful types.

For the certificate, `create_before_destroy = true`. A new certificate is a replacement, and by default Terraform deletes first, which leaves the listener with nothing. With create-before-destroy it creates the new one, moves the listener to it, then deletes the old one; the JSON plan shows `["create","delete"]`. The limit is that both copies must be able to exist at once, so anything with a fixed unique name needs a name that changes, which is what the Lab's queue did with its release suffix.

The others I would mention: `ignore_changes` only for attributes that another system owns on purpose; `replace_triggered_by` when a change elsewhere should force a replacement; preconditions and postconditions to fail early when an assumption is wrong; and, since 1.16, `lifecycle { destroy = false }` to have Terraform forget an object rather than destroy it.

## Follow-ups
### `terraform test` cleanup hits `prevent_destroy`. What happens?
Since 1.14, the cleanup at the end of a test ignores `prevent_destroy`, so test resources are still destroyed.

### Does `create_before_destroy` on one resource affect others?
Yes. Resources it depends on that are replaced in the same apply also get create-before-destroy, so the ordering holds.

## Sources
- Asked in: https://www.datacamp.com/blog/terraform-interview-questions ; https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/ ; https://github.com/bregman-arie/devops-exercises/blob/master/topics/terraform/README.md
- https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle (all `lifecycle` arguments and their limits)
- https://developer.hashicorp.com/terraform/language/expressions/custom-conditions
- https://github.com/hashicorp/terraform/blob/v1.16/CHANGELOG.md (`destroy = false`)
- https://github.com/hashicorp/terraform/blob/v1.14/CHANGELOG.md (test cleanup)
- Error text and `["create","delete"]`: seen on real plans in the lifecycle Lab, Terraform 1.17.3
