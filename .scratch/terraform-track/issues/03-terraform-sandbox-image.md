# 03: Terraform sandbox image

**What to build:** A Terraform Attempt gets a sandbox with `terraform`, the AWS CLI and `jq`, where `terraform init` installs the pinned providers without downloading them.

Source: [the Terraform Track spec](../spec.md), "Terraform sandbox image".

**Blocked by:** none

**Status:** done

- [x] `tracks/terraform/sandbox/Dockerfile` builds `FROM` the same `docker:dind` image the backend uses, and adds `terraform` 1.17.3, AWS CLI v2 and `jq`
- [x] The pinned `hashicorp/aws` and `hashicorp/random` versions are in a filesystem mirror in the image, with a CLI config that installs from it first and falls back to the registry
- [x] The backend builds the image when it is missing, as it pulls `docker:dind` today, and picks it by Track id in code. Content never names an image. The create options (Sysbox, 1 GB, 1 CPU, `labnet`) are unchanged
- [x] Docker and Git Labs still get the plain `docker:dind` sandbox
- [x] Tests: a fixture Lab in a `terraform` fixture Track gets a sandbox where `terraform version`, `aws --version` and `jq --version` succeed, and `terraform init` on a config pinning those providers succeeds with no network access to the registry
- [x] Settle **[unverified]**: AWS CLI v2 on Alpine. Record the install method in a comment

## Notes from implementation (2026-12-14)

- **Registry fallback is per provider, not per version.** With the mirror plus a bare `direct {}`, `terraform init` still asks the registry about the mirrored providers and fails offline. So `terraformrc` excludes `hashicorp/aws` and `hashicorp/random` from `direct`: those two install only from the mirror, and every other provider comes from the registry. A Lab must pin exactly the mirrored versions (aws 6.75.0, random 3.9.1, in `tracks/terraform/sandbox/versions.tf`).
- **AWS CLI v2 on Alpine:** settled. AWS's installer needs glibc, so the image uses Alpine's `aws-cli` package, which is v2 (2.40.2 on the current `docker:dind`). Unpinned: it follows the Alpine release under `docker:dind`.
- The image is tagged `dip-sandbox-terraform:<hash of tracks/terraform/sandbox/>`, so editing the folder rebuilds it. It is about 850 MB, and the first build takes about 3 minutes.
- Test: `server/selftest.test.ts` self-tests `server/fixtures/selftest/terraform/labs/st-terraform` on an internal network. The fixture ships a lock file made from the registry, so init is checked against the mirror.
