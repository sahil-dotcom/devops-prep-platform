# 01: AWS bootstrap configuration and README steps

**What to build:** The Learner sets up their AWS sandbox account once, from Terraform they can read, and never handles access keys.

Source: [the Terraform Track spec](../spec.md), "AWS account and bootstrap", stories 1 and 2.

**Blocked by:** none

**Status:** done

- [x] `tracks/terraform/bootstrap/` holds a Terraform configuration that creates:
  - the Lab role, trusted by the Learner's Identity Center role, with a 1 h maximum session;
  - its policy, also attached as its permissions boundary. It allows only S3 (`tftrack-*` buckets), DynamoDB, SQS, SNS, SSM, the Resource Groups Tagging API and `sts:GetCallerIdentity`. Scoped by resource name `tftrack-*` instead of tags (see Comments). Everything is denied outside `TFTRACK_REGION`, with a `NotAction` exemption for global services. No IAM writes;
  - the versioned, private state bucket (`tftrack-state-*`);
  - a budget of USD 5 with an email alert, and a budget action that attaches a deny policy to the Lab role
- [x] Outputs give every `.env` value: `TFTRACK_ACCOUNT_ID`, `TFTRACK_REGION` (default `us-east-1`), `TFTRACK_ROLE_ARN`, `TFTRACK_STATE_BUCKET`. `.env.example` lists them with `AWS_PROFILE`
- [x] README section, in order: create a sandbox account on the Paid plan (not the Free plan: it is suspended and its data erased after 6 months unless upgraded); set up an Identity Center profile; `aws sso login`; apply the bootstrap with admin rights; copy the outputs into `.env`. It also documents the optional SCP (region deny; deny EC2, NAT, RDS, KMS `CreateKey`, Secrets Manager `CreateSecret`) for accounts in an Organization
- [x] `terraform fmt -check`, `terraform validate` and tflint pass on the bootstrap; providers pinned, `.terraform.lock.hcl` included
- [x] No access keys, account ids or emails in committed files; the budget email and the trusted principal are variables

## Comments

**2026-12-14, Claude:** Done. Nothing was applied to AWS; that is ticket 02.
- `tracks/terraform/bootstrap/`: `versions.tf` (AWS provider `~> 6.0`, locked at 6.75.0), `variables.tf` (`region`, `sso_permission_set`, `budget_email`, `budget_limit_usd`), `main.tf`, `outputs.tf` (one `env` output to paste into `.env`), `.terraform.lock.hcl`, and `optional-scp.json`. `fmt -check`, `validate` and tflint pass.
- **Deviation from the spec: scoped by name, not by tag.** The Lab role allows `s3:*`, `sqs:*`, `sns:*`, `dynamodb:*` and `ssm:*` only on resources named `tftrack-*` (SSM: `parameter/tftrack*`). Names behave the same for every action in these services. Tag conditions differ per service and action, and the research left them unverified. Tags are still how cleanup finds things (default tags from the environment, ticket 04). Spec updated to match. **Every Lab must name its resources `tftrack-*`.**
- Also in the policy: list calls and `sts:GetCallerIdentity` on `*`; `kms:Encrypt`/`Decrypt`/`GenerateDataKey` only with `kms:ViaService = ssm.<region>.amazonaws.com` (SecureString with the AWS managed key, L11); a deny outside the region (NotAction `iam:*`, `sts:*`, `s3:ListAllMyBuckets`); a deny on deleting or loosening the state bucket.
- Lab role trust: account root with `ArnLike aws:PrincipalArn` on `.../sso.amazonaws.com/*AWSReservedSSO_<permission set>_*`. The `*` covers both Identity Center ARN shapes: with a region segment, and without one when the identity source is in us-east-1 (https://docs.aws.amazon.com/singlesignon/latest/userguide/referencingpermissionsets.html).
- Budget action: the deny-all policy is attached by a `tftrack-budget-action` role that can only attach or detach that one policy on the Lab role. Its trust uses `aws:SourceArn` and `aws:SourceAccount` (https://docs.aws.amazon.com/cost-management/latest/userguide/cross-service-confused-deputy-prevention.html). I added account-wide S3 Block Public Access, not in the ticket, because the Lab role has `s3:*` on `tftrack-*` buckets, including `PutBucketPolicy`.
- **Policy validation:** IAM Access Analyzer `ValidatePolicy` ran on all six documents, rendered with account 111122223333 and us-east-1: the Lab policy, the deny-all, the budget role's inline policy, both trust policies, and the SCP. All return no findings. The only earlier finding was a redundant `tftrack-*/*` ARN, which I removed before re-validating.
- The bootstrap's own resources are tagged `Project = tftrack-bootstrap`, never `Track`, so the sweep (ticket 08) cannot delete them.
- `.env.example` and `.gitignore` added: `.env`, the bootstrap's `.terraform/`, `terraform.tfstate*` and `terraform.tfvars` are ignored. The README has a "Terraform Track setup" section.
- I also added `tracks/terraform/track.yaml` (ticket 06's first item), so the loader does not warn. The Track shows "No Labs yet" until Labs exist.
- Open: the exact list of list actions is a first cut. Ticket 06 will show whether `plan` or `apply` needs a read action on `*` that is missing (for example a `Describe*` without resource-level permissions).
