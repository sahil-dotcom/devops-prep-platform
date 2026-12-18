# Refactor count to for_each with zero destroys

This Lab works on your real AWS sandbox account. The terminal's `terraform` and `aws` already have short-lived credentials for the Lab role, and `terraform init` has run.

The team made three SQS queues from one list with `count`: `tftrack-orders-…`, `tftrack-payments-…` and `tftrack-refunds-…`. Setup has applied it, so they exist in AWS and in state as `aws_sqs_queue.q[0]`, `q[1]` and `q[2]`. Payments is now retired. Taking `"payments"` out of the list would shift refunds from `q[2]` to `q[1]`, and Terraform would replace queues that still hold messages.

Change `main.tf` so that:

- the queues come from `for_each` over the names, so each one's address is its name: `aws_sqs_queue.q["orders"]` and `aws_sqs_queue.q["refunds"]`;
- payments is gone, from the code and from AWS;
- orders and refunds are the queues that exist now, not new queues with the same names.

```sh
terraform state list
terraform plan    # read every line before you apply
terraform apply
terraform plan    # should now say: No changes
```

`/lab` holds:

- `provider.tf`: the AWS provider, locked to your sandbox account. Read it, but leave it as it is.
- `versions.tf` and `.terraform.lock.hcl`: the pinned versions.
- `main.tf`: the queues with `count`. This is where you work.

The check reads your state and AWS. It passes when:

- state has `aws_sqs_queue.q["orders"]` and `aws_sqs_queue.q["refunds"]`, and no `q[0]`, `q[1]` or `q[2]`
- the orders and refunds queues in AWS were created when setup ran: a queue deleted and created again has the same name and URL, but a new creation time
- the payments queue is out of state and deleted in AWS
- `terraform plan` has nothing to change

The check never applies for you. Then press **Check**.

State stays in `/lab/terraform.tfstate`. When you leave the Lab unfinished, the app keeps it with your files, and the queues wait for you. Once you have passed or given up, leaving the Lab destroys them.
