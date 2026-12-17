---
id: cicd-canary-rollback
track: cicd
level: senior
title: "Rolling update vs canary: pick one and automate the rollback"
---
Your service runs on Amazon ECS and is deployed from GitHub Actions. What is the difference between a rolling (linear) update and a canary release? Pick one for this service and show how a bad release rolls itself back.

## Key points
- Canary shifts a first increment, then the rest after a bake time, for example `CodeDeployDefault.ECSCanary10Percent5Minutes`.
- Linear shifts equal increments on an interval, for example `CodeDeployDefault.ECSLinear10PercentEvery1Minutes`; all-at-once shifts everything.
- Automatic rollback on deployment failure, or when an alarm threshold is met, redeploys the last known good revision.
- A rollback is a new deployment with a new id, not a restore.
- The GitHub side: one deploy job per environment, gated by protection rules, passing the image tag via job outputs.

## Model answer
Both shift traffic in steps. A linear update moves equal increments on a fixed interval, for example `CodeDeployDefault.ECSLinear10PercentEvery1Minutes`: ten steps of 10%, one a minute. A canary moves a small first increment, waits a bake time, then moves the rest, for example `CodeDeployDefault.ECSCanary10Percent5Minutes`: 10% for five minutes, then 90%. All-at-once moves everything in one go.

I pick canary for a user-facing service. Linear exposes more and more users steadily; canary exposes only 10% while you learn whether the release is bad, and the bake time gives alarms time to fire.

The rollback is automatic in CodeDeploy, not in the workflow: I enable rollback on deployment failure and on alarms, and attach CloudWatch alarms on the new version's error rate and latency. If an alarm crosses its threshold during the bake, CodeDeploy stops shifting and redeploys the last known good revision. That rollback is a new deployment with its own id, not a restore, so it shows up in the deployment history like any other.

On the GitHub side: a `build` job publishes the image and exposes its tag as an output; one deploy job per environment reads `needs.build.outputs.<name>`, declares its `environment:` so protection rules gate it, and starts the CodeDeploy deployment with that tag. The workflow hands over to CodeDeploy and reports the result; it does not reimplement traffic shifting.

## Follow-ups
### Why can a Network Load Balancer limit your ECS options?
With an NLB, only `CodeDeployDefault.ECSAllAtOnce` is supported.

### Why pass the image tag between jobs instead of rebuilding in the deploy job?
So each environment deploys the exact image that was built and tested once. A rebuild can pull different dependencies and ship something nobody tested.

## Sources
- Asked in: https://www.datacamp.com/blog/devops-interview-questions
- https://docs.aws.amazon.com/codedeploy/latest/userguide/deployment-configurations.html
- https://docs.aws.amazon.com/codedeploy/latest/userguide/deployments-rollback-and-redeploy.html
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idenvironment
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idoutputs
