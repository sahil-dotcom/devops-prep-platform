# Protect the table, replace the queue without a gap

This Lab works on your real AWS sandbox account. The terminal's `terraform` and `aws` already have short-lived credentials for the Lab role, and `terraform init` has run.

Setup has applied two resources:

- the DynamoDB table `tftrack-orders-<suffix>`, which holds every order. A `terraform destroy` run by mistake, or a change that replaces it, would lose them all. Terraform must refuse to destroy it.
- the queue `tftrack-jobs-<suffix>-<release>`, whose name changes on every release (`var.release`, now `r1`). Workers poll it all the time, so during a release the new queue must exist before the old one is deleted.

`/lab` holds:

- `provider.tf`: the AWS provider, locked to your sandbox account. Read it, but leave it as it is.
- `versions.tf` and `.terraform.lock.hcl`: the pinned versions.
- `main.tf`: the table and the queue. This is where you work.

```sh
terraform plan -destroy                 # today: it would destroy both
terraform plan -var release=r2          # today: the queue is deleted, then created
```

Do not apply either of those plans. Change `main.tf` until both say what the team needs, then `terraform apply`.

The check plans, and never applies. It passes when:

- `terraform plan -destroy` fails because the table has `prevent_destroy`
- `terraform plan -var release=checkrun` creates the new queue, then deletes the old one
- that plan leaves the table alone
- `terraform plan` has nothing to change

Then press **Check**.

State stays in `/lab/terraform.tfstate`. When you leave the Lab unfinished, the app keeps it with your files. Once you have passed or given up, leaving the Lab deletes the table with the AWS CLI, since `prevent_destroy` blocks Terraform, then destroys the queue.
