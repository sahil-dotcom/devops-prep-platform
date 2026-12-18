# Get the password out of state

This Lab works on your real AWS sandbox account. The terminal's `terraform` and `aws` already have short-lived credentials for the Lab role, and `terraform init` has run.

The project generates a database password with `random_password` and stores it in SSM Parameter Store as `/tftrack/<suffix>/db_password`, a `SecureString` encrypted with the AWS managed key `aws/ssm`. The output is marked `sensitive`. Security found the password in plain text in the state file, which is in the state bucket at `attempts/<AttemptId>/terraform.tfstate`. The database is made up, and the value starts with `fake-`: it is a practice password, but treat it as if it were real.

Change the configuration so that the parameter still gets a generated password, but neither state nor any output contains it. The old password has leaked, so the parameter must end up with a new one.

`/lab` holds:

- `provider.tf`: the AWS provider, locked to your sandbox account. Read it, but leave it as it is.
- `versions.tf` and `.terraform.lock.hcl`: the pinned versions, with the `random` provider.
- `backend.tf`: the `s3` backend. Setup gave `terraform init` the bucket and key. Leave it as it is.
- `main.tf` and `outputs.tf`: the password and its output. This is where you work.

```sh
terraform state pull | grep -c fake-        # how many times state holds the password
aws ssm get-parameter --name "/tftrack/$(terraform output -raw suffix)/db_password" --with-decryption --query Parameter.Value --output text
```

The check reads the parameter, your state and your outputs. It never prints the password. It passes when:

- the parameter holds a password
- that password is nowhere in state
- no output contains it
- it is not the password that leaked
- `terraform plan` has nothing to change

The check never applies for you. Then press **Check**.

State stays in the state bucket. Once you have passed or given up, leaving the Lab destroys the parameter and deletes every version of this Attempt's objects in the state bucket: the bucket is versioned, so the older versions of the state still hold the leaked password until then. The state bucket itself stays until you delete it on the Terraform Track page.
