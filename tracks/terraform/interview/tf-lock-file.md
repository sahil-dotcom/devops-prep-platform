---
id: tf-lock-file
track: terraform
level: beginner
title: Should .terraform.lock.hcl be committed?
fromLab: tf-provider-pinning
file: .terraform.lock.hcl
---
Here is the `.terraform.lock.hcl` from the provider-pinning Lab. A new joiner sees this file change after `terraform init` and wants to add it to `.gitignore`. What is it for, and what should the team do?

## Key points
- It records, per provider, the selected `version`, the `constraints` considered, and `hashes` (`h1:` and `zh:`).
- Commit it, so provider changes go through code review.
- `init` reuses the recorded version; only `init -upgrade` picks the newest version the constraints allow and rewrites the hashes.
- A downloaded package that matches none of the recorded checksums makes `init` fail.
- Modules are not locked, only providers; pin module versions yourself.
- For mixed laptops and CI, `terraform providers lock -platform=linux_amd64 -platform=darwin_arm64` records hashes for each platform.

## Model answer
It is the dependency lock file. For each provider it records the version Terraform selected, the constraints it was selected against, and checksums of the package: `h1:` hashes of the unpacked package and `zh:` hashes of the release zips. On the next `init`, Terraform installs exactly that version even if a newer one matches the constraint, and refuses a package whose checksum does not match. Only `terraform init -upgrade` moves to a newer version and rewrites the entry.

So it must be committed. It is what makes every laptop and every CI run use the same provider build, and it turns a provider upgrade into a visible diff someone reviews. If it is ignored, each fresh clone picks the newest allowed version, and two people can plan with different providers.

The usual reason it "keeps changing" is platforms. `init` records only the hash for the machine it ran on, so a Mac adds `darwin_arm64` hashes after Linux CI wrote `linux_amd64` ones. In the Lab I fixed that with `terraform providers lock -platform=linux_amd64 -platform=darwin_arm64`, which writes one `h1:` per platform plus the release's `zh:` list, so the file is complete for everyone. Note that it covers providers only: modules need their own exact version pins.

## Follow-ups
### How do you make CI fail rather than silently change the lock file?
`terraform init -lockfile=readonly`. It verifies the checksums but refuses to change the file, so a lock file that does not match the configuration fails the job.

### A teammate deletes the lock file to fix a checksum error. What is wrong with that?
It throws away the reviewed versions and hashes, and the next `init` may pick a newer provider. Run `terraform providers lock` for the missing platform instead.

## Sources
- Asked in: https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/ ; https://discuss.hashicorp.com/t/provider-lock-hash-list-value-changed/53415
- https://developer.hashicorp.com/terraform/language/files/dependency-lock (contents, commit, `-upgrade`, checksums, modules not locked)
- https://developer.hashicorp.com/terraform/cli/commands/providers/lock
- https://developer.hashicorp.com/terraform/cli/commands/init (`-lockfile=readonly`)
