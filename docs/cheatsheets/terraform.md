# Terraform cheatsheet

Covers every command and subcommand in `terraform -help` (Terraform 1.17). Flags were taken from each command's `-help`.

Global form: `terraform [-chdir=DIR] <command> [options]`. `-chdir` must come before the command.

---

## Core workflow

```bash
terraform init          # download providers/modules, set up backend
terraform fmt           # format code
terraform validate      # check syntax and types
terraform plan          # show what would change
terraform apply         # make the changes
terraform destroy       # delete everything in state
```

## init

```bash
terraform init                                  # initialize the working directory
terraform init -upgrade                         # newest provider/module versions allowed by constraints
terraform init -reconfigure                     # ignore existing backend config
terraform init -migrate-state                   # move state to a new backend
terraform init -force-copy                      # migrate state without asking
terraform init -backend=false                   # skip backend (CI lint jobs)
terraform init -backend-config=prod.hcl         # partial backend config from a file
terraform init -backend-config="bucket=my-bkt"  # ...or key=value
terraform init -get=false                       # don't fetch modules
terraform init -from-module=<source>            # copy a module into an empty dir first
terraform init -plugin-dir=<path>               # providers from a local dir only (air-gapped)
terraform init -lockfile=readonly               # fail if .terraform.lock.hcl would change
terraform init -input=false                     # never prompt (CI)
terraform init -no-color                        # plain output for logs
terraform init -json                            # machine-readable output
terraform init -lock=false                      # don't lock state (risky)
terraform init -lock-timeout=30s                # wait for the lock before failing
terraform init -ignore-remote-version           # HCP Terraform: skip version check
terraform init -test-directory=<path>           # where test files live (default tests/)
terraform init -var 'k=v'                       # set a variable
terraform init -var-file=f.tfvars               # load variables from a file
```

## plan

```bash
terraform plan                                  # preview changes
terraform plan -out=tfplan                      # save plan; apply exactly this later
terraform plan -var 'region=us-east-1'  -var-file=prod.tfvars  # set variables inline and from file
terraform plan -target=aws_instance.web         # limit to one resource (exceptional use only)
terraform plan -replace=aws_instance.web        # force recreate (replaces taint)
terraform plan -destroy                         # preview a destroy
terraform plan -refresh-only                    # only detect drift, change nothing
terraform plan -refresh=false                   # skip reading real infra (faster, riskier)
terraform plan -detailed-exitcode               # exit 0 no changes, 1 error, 2 changes (drift checks in CI)
terraform plan -generate-config-out=gen.tf      # write HCL for import blocks
terraform plan -parallelism=20                  # default 10
terraform plan -compact-warnings -no-color -input=false  # short warnings, plain output, no prompts
terraform plan -lock=false                      # don't lock state (risky)
terraform plan -lock-timeout=60s                # wait for the lock before failing
terraform plan -state=<file>                    # legacy local state path
```

## apply

```bash
terraform apply                                 # plan, ask, then make changes
terraform apply tfplan                          # apply a saved plan (no prompt)
terraform apply -auto-approve                   # apply without the prompt
terraform apply -target=<addr>                  # apply only this resource and its deps
terraform apply -replace=<addr>                 # destroy and recreate this resource
terraform apply -refresh-only                   # accept drift into state
terraform apply -destroy                        # same as terraform destroy
terraform apply -var 'k=v'  -var-file=f.tfvars  # set variables inline and from file
terraform apply -parallelism=n  -input=false  -no-color  -compact-warnings  # concurrency, no prompts, plain output
terraform apply -lock=false                     # don't lock state (risky)
terraform apply -lock-timeout=60s               # wait for the lock before failing
terraform apply -state=path  -state-out=path  -backup=path   # legacy local state
```

## destroy

```bash
terraform destroy                               # delete all managed resources
terraform destroy -auto-approve                 # destroy without the prompt
terraform destroy -target=aws_s3_bucket.logs    # destroy one resource only
```

Takes the same flags as `apply -destroy`.

## fmt and validate

```bash
terraform fmt                                   # format files in current dir
terraform fmt -recursive                        # include subdirectories
terraform fmt -check                            # exit non-zero if unformatted (CI)
terraform fmt -diff                             # show changes
terraform fmt -write=false  -list=false  -no-color  # don't write, don't list files, plain output
terraform validate                              # check the configuration is valid
terraform validate -json                        # machine-readable result
terraform validate -no-color                    # plain output
terraform validate -no-tests                    # skip .tftest.hcl files
terraform validate -test-directory=<path>       # where test files live
terraform validate -query                       # also validate .tfquery.hcl files
```

## Inspect state and outputs

```bash
terraform show                                  # current state, readable
terraform show tfplan                           # saved plan, readable
terraform show -json tfplan                     # machine-readable (policy tools)
terraform output                                # all outputs
terraform output <name>                         # one output value
terraform output -raw <name>                    # no quotes, for scripts
terraform output -json                          # all outputs as JSON
terraform output -state=path -no-color          # read a local state file, plain output
terraform graph | dot -Tsvg > graph.svg         # dependency graph (Graphviz)
terraform graph -type=plan|plan-refresh-only|plan-destroy|apply  # graph for one operation type
terraform graph -plan=tfplan                    # graph of a saved plan
terraform graph -draw-cycles                    # highlight dependency cycles
terraform graph -module-depth=n                 # limit module nesting shown
terraform graph -format=<fmt>                   # output format
terraform console                               # REPL for expressions: > var.x, > length(...)
terraform console -plan                         # evaluate against a planned state
terraform console -scope=module.<name>          # evaluate inside a module
terraform console -state=path  -var 'k=v'       # use a local state file, set a variable
terraform modules                               # declared modules and resolved versions
terraform modules -json                         # modules as JSON
terraform version                               # terraform + provider versions
terraform version -json                         # versions as JSON
terraform -version                              # same as terraform version
```

## state

```bash
terraform state list                            # every resource address in state
terraform state list 'module.vpc'               # filter
terraform state list -id=<id>                   # find a resource by its cloud ID
terraform state show aws_instance.web           # attributes of one resource
terraform state mv <src> <dst>                  # rename/move without destroy (prefer moved block)
terraform state mv -dry-run <src> <dst>         # preview the move
terraform state rm <addr>                       # forget a resource, leave it in the cloud (prefer removed block)
terraform state pull > backup.tfstate           # download remote state
terraform state push backup.tfstate             # upload state (dangerous)
terraform state push -force <file>              # push even if lineage/serial don't match
terraform state replace-provider <old-addr> <new-addr>  # change a provider's source address in state
terraform state identities                      # list resource identities in state
```

Most state subcommands accept `-dry-run`, `-lock=false`, `-lock-timeout`, `-state=path`, `-backup=path`.

## import (bring existing infra under Terraform)

```bash
terraform import aws_s3_bucket.logs my-bucket-name  # import a bucket by name
terraform import 'aws_instance.web[0]' i-0abc123  # import into a count index
terraform import 'module.vpc.aws_vpc.this' vpc-123  # import into a module's resource
terraform import -config=path                   # config dir to read
terraform import -var 'k=v' -var-file=f         # set variables
terraform import -input=false -no-color         # no prompts, plain output
terraform import -lock=false -lock-timeout=30s  # state locking options
terraform import -ignore-remote-version         # HCP Terraform: skip version check
```

Preferred since 1.5: an `import` block, then `terraform plan -generate-config-out=gen.tf`:

```hcl
import {
  to = aws_s3_bucket.logs
  id = "my-bucket-name"
}
```

## query (find unmanaged resources, 1.14+)

```bash
terraform query                                 # runs list blocks in *.tfquery.hcl
terraform query -generate-config-out=gen.tf     # write import + resource config for results
terraform query -json                           # machine-readable results
terraform query -var 'k=v'  -var-file=f         # set variables
terraform query -policies=<dir>                 # check found resources against policies
```

## workspace

```bash
terraform workspace list                        # list workspaces (* = current)
terraform workspace show                        # print current workspace
terraform workspace new dev                     # create and switch to a workspace
terraform workspace select dev                  # switch workspace
terraform workspace select -or-create dev       # switch, creating it if missing
terraform workspace delete dev                  # delete an empty workspace
terraform workspace delete -force dev           # even if it still has resources
```

Each workspace has its own state file under one backend. `terraform.workspace` holds the name in HCL.

## providers

```bash
terraform providers                             # providers needed by config and state
terraform providers lock -platform=linux_amd64 -platform=darwin_arm64   # hashes for every OS
terraform providers mirror ./mirror             # download providers for offline use
terraform providers schema -json                # every resource/attribute schema
terraform metadata functions -json              # all built-in function signatures
```

## Modules

```bash
terraform get                                   # download modules only
terraform get -update                           # re-download to latest allowed
terraform get -test-directory=path -no-color    # include test modules, plain output
```

## test (.tftest.hcl)

```bash
terraform test                                  # run all .tftest.hcl tests
terraform test -filter=tests/s3.tftest.hcl      # run one test file
terraform test -verbose                         # print plan/state for each run block
terraform test -json                            # machine-readable output
terraform test -var 'k=v' -var-file=f           # set variables
terraform test -test-directory=tests            # where test files live
terraform test -cloud-run=<private-registry-module-source>  # run tests remotely in HCP Terraform
```

Creates real infrastructure (unless `command = plan` or mocks are used) and tries to destroy it afterwards.

## Locks and recovery

```bash
terraform force-unlock <LOCK_ID>                # release a stuck state lock
terraform force-unlock -force <LOCK_ID>         # no prompt
```

## HCP Terraform / Terraform Enterprise

```bash
terraform login [hostname]                      # store API token (default app.terraform.io)
terraform logout [hostname]                     # remove the stored token
terraform stacks <subcommand>                   # manage Stacks (needs HCP Terraform)
```

## Deprecated (still listed; know them for interviews)

```bash
terraform refresh                               # = apply -refresh-only -auto-approve; use plan/apply -refresh-only
terraform taint <addr>                          # mark for recreate; use -replace=<addr>
terraform untaint <addr>                        # remove the taint mark
terraform env ...                               # old name for workspace (removed)
```

## Config blocks that replace commands

```hcl
moved {                                         # replaces terraform state mv
  from = aws_instance.old
  to   = aws_instance.new
}

removed {                                       # replaces terraform state rm
  from = aws_instance.web
  lifecycle { destroy = false }
}

import {                                        # replaces terraform import
  to = aws_instance.web
  id = "i-0abc123"
}
```

## Secrets from Vault

Use the `vault` provider. Read secrets with `ephemeral` resources so they never reach state. Examples are in [vault.md § Vault with Terraform](vault.md#17-vault-with-terraform).

## Environment variables

```bash
TF_LOG=TRACE|DEBUG|INFO|WARN|ERROR|OFF          # logging
TF_LOG_CORE / TF_LOG_PROVIDER                   # split core vs provider logs
TF_LOG_PATH=./tf.log                            # write logs to a file
TF_VAR_region=us-east-1                         # sets var.region
TF_CLI_ARGS="-no-color"                         # extra args for every command
TF_CLI_ARGS_plan="-parallelism=20"              # extra args for one command
TF_INPUT=0                                      # never prompt
TF_IN_AUTOMATION=1                              # shorter output for CI
TF_DATA_DIR=.terraform-alt                      # instead of .terraform/
TF_WORKSPACE=dev                                # pick workspace
TF_PLUGIN_CACHE_DIR=~/.terraform.d/plugin-cache # share providers across projects
TF_CLI_CONFIG_FILE=~/.terraformrc               # CLI config file location
TF_REGISTRY_CLIENT_TIMEOUT=15                   # registry request timeout in seconds
TF_STACKS_HOSTNAME / TF_CLOUD_HOSTNAME          # HCP Terraform / TFE host
TF_CLOUD_ORGANIZATION / TF_CLOUD_PROJECT        # HCP Terraform org and project
TF_IGNORE=trace                                 # debug .terraformignore
```

## Files Terraform creates

| File | Commit it? | What it is |
| ---- | --------- | ---------- |
| `.terraform/` | No | Downloaded providers and modules |
| `.terraform.lock.hcl` | **Yes** | Pinned provider versions and hashes |
| `terraform.tfstate` / `.backup` | **Never** (secrets inside) | State, if using local backend |
| `*.tfvars` | Only without secrets | Variable values |
| `tfplan` | No | Saved plan (contains secrets) |

## Interview quick answers

- **What is state?** Terraform's map from your config to real resource IDs. Store it remotely (S3 backend with `use_lockfile = true`, or S3 + DynamoDB lock table on older versions) with encryption and versioning.
- **Drift:** `terraform plan -refresh-only` shows it; `apply -refresh-only` accepts it into state; a normal `apply` reverts it to match code.
- **Rename a resource without destroying it:** `moved` block (or `terraform state mv`).
- **Stop managing a resource without deleting it:** `removed` block with `destroy = false` (or `terraform state rm`).
- **Force recreate:** `terraform apply -replace=<addr>` (taint is deprecated).
- **Plan in CI, apply later:** `plan -out=tfplan`, then `apply tfplan` so exactly the reviewed plan runs.
- **Stuck lock:** find the lock ID in the error, check no run is active, `terraform force-unlock <ID>`.
- **`count` vs `for_each`:** count keys by index (removing one shifts the rest), for_each keys by map/set key (stable).
- **`-target`:** for emergencies only; it skips dependencies outside the target.
