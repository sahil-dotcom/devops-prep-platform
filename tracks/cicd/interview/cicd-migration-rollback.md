---
id: cicd-migration-rollback
track: cicd
level: senior
title: The migration succeeded but the app deploy failed, leaving prod broken
---
Your release workflow runs a `migrate` job against the production database, then a `deploy` job for the new app version. Today the migration succeeded, the deploy failed, and the old app version, still running, now errors against the new schema. Prod is broken. How do you recover, and how do you design the pipeline so this cannot happen again?

## Key points
- Make migrations backward compatible (expand first, contract later) so old code runs on the new schema.
- Order jobs with `needs`; a rollback job uses `if: failure()` on the deploy.
- Re-running failed jobs reuses the same commit, and the outputs of jobs that are not re-run.
- Keep the deployable artifact past the default retention for rollback (a registry or longer retention).
- Serialize prod deploys with `concurrency`, and never `cancel-in-progress` on them.

## Model answer
The root cause is a migration the old code cannot live with, such as a renamed or dropped column. So the fix is in how migrations are written, not only in the workflow: expand, then contract. A release only adds things, new columns and tables, in a backward compatible way, so the old version keeps working on the new schema. Code that uses the new shape ships next. Dropping what the old code needed happens in a later release, once nothing reads it. With that rule, "migration succeeded, deploy failed" leaves prod working on the old version, and the deploy can simply be retried.

In the workflow: `deploy` has `needs: migrate`, so it never runs on a failed migration. A `rollback` job has `needs: deploy` and `if: failure()`, and redeploys the previous release. That needs the previous artifact to still exist, so I keep release images in a registry, or set artifact retention longer than the default, instead of relying on a 90-day-or-less workflow artifact. Production deploys share a `concurrency` group with `cancel-in-progress: false`, so a second push cannot start migrating while the first release is half done, and a running release is never cancelled mid-migration.

For today: if the app fails against the new schema, either roll the schema forward with a small fix that makes the old code work, or roll the migration back if it has a tested down step, then deploy again.

## Follow-ups
### Why is "just re-run the deploy job" not always safe?
A re-run uses the original commit, and re-running all failed jobs re-runs their dependants too. If the migration is re-run and is not idempotent, it applies twice.

### Where does the rollback job get the previous version from?
From an immutable tag in the registry, recorded by the last successful release. Rebuilding an old commit may not reproduce the same image.

## Sources
- Asked in: https://adhdecode.com/interviews/github-actions/debugging-and-troubleshooting/
- https://docs.aws.amazon.com/whitepapers/latest/blue-green-deployments/best-practices-for-managing-data-synchronization-and-schema-changes.html
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idneeds
- https://docs.github.com/en/actions/reference/workflows-and-actions/expressions#status-check-functions
- https://docs.github.com/en/actions/how-tos/manage-workflow-runs/re-run-workflows-and-jobs
- https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/enabling-features-for-your-repository/managing-github-actions-settings-for-a-repository
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#concurrency
- Unverified: the idempotency point in the first Follow-up, and the second Follow-up, are practice rather than traced to a primary source.
