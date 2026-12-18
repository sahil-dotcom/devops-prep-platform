# 13: Terraform Interview Questions

**What to build:** The Learner can answer the 31 Terraform Interview Questions, 8 Beginner, 12 Intermediate and 11 Senior, all passing the structural check.

Source: [the Terraform Track spec](../spec.md), syllabus (question ids and Lab links); research Part 2 (prompts, Key points, sources, Follow-ups).

**Blocked by:** 10, 11, 12 (a linked Lab's file must exist)

**Status:** done

- [x] One file per question under `tracks/terraform/interview/`, in the Docker format: frontmatter `id`, `track`, `level`, `title`, optional `fromLab` and `file`; prompt, `## Key points`, `## Model answer`, `## Follow-ups`, `## Sources`
- [x] The four renamed ids: `tf-version-constraints`, `tf-refactor-count`, `tf-console-drift`, `tf-lock-after-crash`
- [x] `fromLab` links as in the spec's table, with `file` set to the Lab file the question is about; 14 standalone
- [x] Model answers written; every Key point keeps its primary source URL; anything left **[unverified]** in research is either verified or left out
- [x] All 31 pass the structural check at startup, and none is hidden

## Comments

**2026-12-18, implementation notes**

- **Built:** 31 files under `tracks/terraform/interview/`, in the Docker format: 8 Beginner, 12 Intermediate, 11 Senior. Ids as research Part 2, with the four renames. 17 are linked as in the spec's table, 14 standalone. Files chosen: `main.tf` for `tf-count-to-for-each` (3 questions), `tf-fix-validate`, `tf-drift`, `tf-lifecycle-protect` (2), `tf-removed-handoff` and `tf-stale-lock` (the Learner's import of the DLQ, not the non-editor `backend.tf`); `versions.tf` and `.terraform.lock.hcl` for `tf-provider-pinning`; `outputs.tf` (`tf-sensitive-variable`) and `main.tf` (`tf-secrets-in-state`) for `tf-secret-leak`; `import.tf`; `backend.tf` for `tf-remote-backend` (2); `tests/bucket.tftest.hcl`. Linked prompts say which Lab file is shown; `tf-console-drift`'s scenario now matches its Lab (queue retention and tags, not a security group).
- **Sources:** as in the Docker questions, Key points carry no inline URLs (they are tick boxes); each question's `## Sources` lists every Key point's primary URL, with a short note of what it backs, plus the "Asked in" pages. One bullet per Key point, as the loader reads them.
- **Test:** `server/questions.test.ts` gains "the Terraform Track's 31 Interview Questions pass the structural check, 17 linked to a Lab file": no warnings, 8/12/11, the exact `fromLab` per id (the loader checks each `file` exists in the Lab).
- **[unverified] settled**, against primary docs (fetched 2026-12-18) or by running Terraform 1.17.3 locally (`hashicorp/terraform:1.17.3`, `terraform_data` only, no network, no AWS):
  - 17, count index shift (B4): removing the middle of three gives "`b[1]` will be updated in-place" and "`b[2]` will be destroyed (because index [2] is out of range for count)". Also the `tf-count-to-for-each` Lab's own premise.
  - 18, `moved` with `for_each` (I3): rejected, "An argument named "for_each" is not expected here" and "A single static variable reference is required".
  - 19, `required_version` (B8): https://developer.hashicorp.com/terraform/language/block/terraform ("Terraform prints an error and exits without taking actions"); also seen locally.
  - 22, `prevent_destroy` text and `["create","delete"]`: from ticket 12's notes.
  - 23, backend variables (I6): https://developer.hashicorp.com/terraform/language/backend ("A backend block cannot refer to named values"); locally "Variables not allowed".
  - 24 in part, OPA (S7): https://www.openpolicyagent.org/docs/latest/terraform/ (`terraform show -json`, `opa exec`, `resource_changes`). Conftest left out. Terraform Policy language details left out.
  - 25, AWS provider arguments (S4, S10) and the v6 upgrade guide (S8): the provider's `db_instance` docs (`manage_master_user_password`, `password` "will be stored in the state file", `password_wo`, `deletion_protection`, `final_snapshot_identifier`) and `website/docs/guides/version-6-upgrade.html.markdown`.
  - 26, `terraform_remote_state` (S9): https://developer.hashicorp.com/terraform/language/state/remote-state-data (publish data explicitly; remote state needs the whole snapshot).
  - 27, `TF_VAR_` in state (B7): https://developer.hashicorp.com/terraform/language/values/variables ("Terraform still stores the values of sensitive variables in your state"); locally, a `TF_VAR_` value was in `terraform.tfstate`.
  - 28, merge queue (S6): https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/configuring-pull-request-merges/managing-a-merge-queue.
  - 29 in part, OpenTofu licence (S11): MPL 2.0, from its `LICENSE` file.
  - B5's "the provider schema decides what forces replacement": https://developer.hashicorp.com/terraform/plugin/framework/resources/plan-modification (`RequiresReplace`).
- **[unverified] left out:** 29's OpenTofu default registry; 30 (whether OpenTofu has ephemeral, write-only, `query`, actions or Terraform Policy, and state compatibility per version): S11 now says these were added to Terraform since the fork and to check OpenTofu's release notes, without claiming either way. The IAM role import id example was also dropped (not checked).
- **Also used from Lab notes:** ticket 11's measured migration result (local `terraform.tfstate` emptied, `.backup` kept, new lineage) in `tf-migrate-backend`; research Part 1's "console holds a lock" is not used (ticket 12 found it does not take the S3 lock).
- **Checks:** startup's loader on `tracks/` reports no hidden question and 31 Terraform questions loaded (175 Key points). No em or en dashes in the new content. No AWS used.
