---
id: cicd-blue-green
track: cicd
level: senior
title: Design a blue-green release driven from GitHub Actions, including rollback
---
Production runs one version of the app behind a load balancer. The team wants blue-green releases, driven from GitHub Actions, with a fast rollback. Design the workflow, and tell me what can still go wrong.

## Key points
- Two identical environments; traffic shifts from blue to green once green is tested; rollback is routing back to blue.
- Send a small fraction of production traffic first ("canary analysis") before the full switch.
- Decouple schema changes: additive and backward compatible before the code switch, deletive after.
- Workflow: build once, deploy to green in a job with `environment: production` (reviewers or a wait timer), switch traffic in a later `needs` job.
- Serialize production deploys with a concurrency group and no cancellation.

## Model answer
Blue is live; green is an identical environment running the new version. I deploy to green, test it while it takes no user traffic, then move traffic from blue to green. Rollback is moving traffic back to blue, which is still running the old version, so it takes seconds and needs no rebuild. Better still, I first send a small share of real traffic to green and watch error rates and latency before the full switch.

In GitHub Actions: a `build` job builds the image once and exposes its tag as a job output, so every later job deploys exactly the same artifact. A `deploy-green` job `needs: build`, declares `environment: production` so required reviewers or a wait timer gate it, and deploys the tag to green and runs smoke tests against it. A `switch` job `needs: deploy-green` shifts traffic, first partly, then fully. Rollback is a job, or a manual `workflow_dispatch` workflow, that points traffic back at blue. The workflow has a `concurrency` group for production with `cancel-in-progress: false`, so two releases never interleave and a running release is never killed half way.

The hard part is the database, which blue and green share. Schema changes must work with both versions at once: additive, backward compatible changes go out before the switch, and deletive ones (dropping a column the old code reads) only after blue is gone. Otherwise rolling back to blue means rolling back to code that cannot read the data.

## Follow-ups
### The new version adds a NOT NULL column. What breaks?
Blue still writes rows without it, so the change is not backward compatible. Add the column nullable first and tighten it after blue is gone.

### Why `cancel-in-progress: false` on the production concurrency group?
Cancelling a release halfway can leave traffic split or green half-deployed. A newer release should wait for the running one to finish.

## Sources
- Asked in: https://www.datacamp.com/blog/devops-interview-questions
- https://docs.aws.amazon.com/whitepapers/latest/blue-green-deployments/introduction.html
- https://docs.aws.amazon.com/whitepapers/latest/blue-green-deployments/best-practices-for-managing-data-synchronization-and-schema-changes.html
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idenvironment
- https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments#required-reviewers
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#concurrency
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idoutputs
