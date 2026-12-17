# 15: Local state, and a state bucket created and deleted from the UI

**What to build:** No S3 bucket stands in the account between Labs. Terraform state lives with the Attempt on the Learner's machine, and the three Labs that teach S3 state use a bucket the Learner creates and deletes from the Terraform Track page.

Source: [the Terraform Track spec](../spec.md), "State", stories 8 and 8a, Decided Question 7.

**Blocked by:** none (04, 05 and 08 are done)

**Status:** ready-for-agent

- [ ] Bootstrap: remove the state bucket, its versioning and public access block, its output line and the `ProtectStateBucket` deny. `fmt -check`, `validate` and tflint still pass. Rerun IAM Access Analyzer `ValidatePolicy` only if it is reachable without the Learner's account; otherwise note it for ticket 02
- [ ] `TFTRACK_STATE_BUCKET` is gone from `.env.example`, `server/main.ts` and the README. The backend derives `tftrack-state-<account>-<region>` and still passes it as `TF_VAR_state_bucket`
- [ ] Local state: every `terraform.tfstate` under `/lab` is saved with the Attempt's copies and put back before `setup.sh` reruns on a rebuild. Never an editor file; never shown in the editor
- [ ] `lab.yaml` accepts `stateBucket: true`. Opening such a Lab while the bucket is not recorded as existing is refused (409) with "Create the state bucket on the Terraform Track page first"
- [ ] Terraform Track page: **Create state bucket** / **Delete state bucket**, whichever applies, with progress and any error shown. API under the Track (for example `POST` and `DELETE /api/tracks/terraform/state-bucket`). Both run the AWS CLI in a throwaway Terraform sandbox with Lab-role credentials, like the sweep. Create: bucket, versioning, tag `Project=tftrack-state`; succeeds if it already exists. Delete: refused (409) while a `stateBucket` Lab has an Active or Starting Attempt; deletes every version and delete marker, then the bucket. SQLite records whether the bucket exists
- [ ] The startup sweep lists and deletes `attempts/<AttemptId>/` keys only when the bucket is recorded as existing, and still never deletes the bucket itself
- [ ] README: the setup steps no longer mention a state bucket; one paragraph on the buttons, and that the bucket costs only while it exists
- [ ] Tests, with the fake AssumeRole and fixture scripts in place of the AWS CLI (no AWS): a state file in `/lab` survives leaving an Active Attempt and coming back; a `stateBucket` fixture Lab is refused without the bucket and opens after Create; Delete is refused while that Lab's Attempt is Active and succeeds after it is Passed and left; the sweep skips state keys when there is no bucket

## Comments
