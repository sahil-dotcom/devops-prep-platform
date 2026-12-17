# Terraform Track Labs run against a real AWS account, not LocalStack

The Terraform Track runs its Labs against a real AWS account. The Learner provides it: a dedicated sandbox account on the Paid plan. The roadmap had planned "Terraform plus LocalStack" so that the app stayed local, offline and free. We dropped LocalStack on 2026-12-14. Since 2026-03-23 even its free Hobby plan needs an auth token for each Learner, and it re-activates online every 24 h. We saw an untokened start fail on this host (exit code 55, "License activation failed"). So LocalStack would not keep the Track offline. It would still add an account sign-up, and the 1 GB sandbox budget would still have to absorb an unmeasured memory cost. Real AWS also matches what interviews probe.

## Consequences

- This is the one exception to "no paid cloud" and to "works offline once the mirror is warm". The Terraform Track needs internet. The Docker MVP is unchanged.
- Credentials are short-lived STS credentials from an assumed Lab role, written into each Terraform sandbox as the file `/root/.aws/credentials` (mode 600) and rewritten every 45 min. Not environment variables: a role chained from an Identity Center session lasts at most 1 h, and a running shell's environment cannot be refreshed. No static access keys are stored in Lab files or the repo. (Amended 2026-12-17; first written as environment variables.)
- The Lab role is limited to S3, DynamoDB, SQS, SNS and SSM, in one region, on resources tagged for the Track, plus the Resource Groups Tagging API so the startup sweep and self-test can find tagged resources. A budget of about USD 5 has an action that denies the role. A forgotten resource costs real money.
- Labs use free-tier services only: no Secrets Manager, customer-managed KMS keys, DynamoDB on-demand, EC2, NAT or RDS.
- The Lab folder needs a new `teardown.sh`, run when an Attempt is Passed, Given up, Reset or abandoned. A sweep deletes anything still tagged with the Attempt id. The Track also needs its own sandbox image with `terraform`, the AWS CLI and `jq`.
- Avoid the AWS Free plan: it ends after 6 months, after which the account is suspended and its data erased unless upgraded.

Evidence: [Terraform research](../../.scratch/terraform-track/research/terraform-research.md) (Decision note, Part 3.0, Part 4), [spec Further Notes](../../.scratch/devops-trainer-mvp/spec.md).
