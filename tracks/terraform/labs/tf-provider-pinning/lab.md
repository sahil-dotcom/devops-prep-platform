# Pin the provider and lock it for two platforms

This Lab works on your real AWS sandbox account, but creates nothing in it: it is about two files, `versions.tf` and `.terraform.lock.hcl`. `terraform init` has run.

`/lab` holds:

- `versions.tf`: the Terraform and provider versions. `hashicorp/random` is required as `>= 3.0`, which also allows 4.0 and every major release after it.
- `.terraform.lock.hcl`: the dependency lock file, committed by CI after an `init` on a Linux runner.
- `main.tf`: one `random_pet`, so the configuration uses `random`. `provider.tf`: the AWS provider for your sandbox account. Leave both as they are.

Two things went wrong last week. A new major release of a provider changed behaviour in a plan nobody had touched, because the constraint let `init -upgrade` take it. And a teammate on a Mac with an Apple chip cannot run `init`: the lock file holds `random`'s checksum for `linux_amd64` only, so the package their machine downloads matches nothing in it.

Fix both:

- pin `hashicorp/random` as HashiCorp recommends for a root module: `~> 3.6`, the tested minor version and any later 3.x, never a new major;
- update the lock file to match, keeping the version it already has;
- give it `random`'s checksums for `linux_amd64` and `darwin_arm64`.

You need `terraform init` and `terraform providers lock`. Look at `.terraform.lock.hcl` after each one: the editor shows it, but it is written by Terraform, not by hand.

The check copies your files to a fresh folder, as CI would, and passes when:

- Terraform reads the constraint for `hashicorp/random` as `~> 3.6`
- the lock file records `~> 3.6` and a `random` version that it allows
- `terraform init -lockfile=readonly` succeeds in that fresh folder
- locking `random` again for `linux_amd64` and `darwin_arm64` adds no checksum, so both are already there

Then press **Check**. The last step asks the Terraform Registry, so it needs the internet.
