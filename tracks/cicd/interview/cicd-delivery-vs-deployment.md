---
id: cicd-delivery-vs-deployment
track: cicd
level: beginner
title: "Continuous delivery or continuous deployment: how would you gate production in GitHub Actions?"
---
What is the difference between continuous delivery and continuous deployment? Your team wants a human to approve every production release. How do you build that gate in GitHub Actions?

## Key points
- Continuous delivery keeps a human release decision; continuous deployment ships every passing change automatically.
- A job with `environment: production` waits for all the environment's protection rules.
- Required reviewers: up to six users or teams, one approval is enough, with optional "prevent self-review".
- Wait timer: 1 to 43,200 minutes; an approval can wait up to 30 days.
- Deployment branches and tags restrict which refs can deploy.

## Model answer
Both keep every change releasable: built, tested and packaged by the pipeline. Continuous delivery stops before production and leaves the release as a human decision; continuous deployment ships every change that passes, with no person in the loop. We want delivery.

In GitHub Actions the gate is an environment. I create `production` under the repository's environments and put the deploy job on it with `environment: production`. When the run reaches that job, it waits until every protection rule of the environment passes; the jobs before it, build and test, are unaffected.

The rules I set: required reviewers, a list of up to six users or teams where one approval is enough, with "prevent self-review" on so the person who pushed cannot approve their own change. Deployment branches and tags limited to `main` or release tags, so a feature branch cannot deploy even if someone approves it. Optionally a wait timer, from 1 to 43,200 minutes, for example to let a staging soak finish. A pending approval expires after 30 days.

The environment also holds the production secrets, which the job only receives after approval, and the deployments page records who approved what. Moving to continuous deployment later is just removing the reviewer rule.

## Follow-ups
### On a private repo on the Team plan the reviewers option is missing. Why?
On the Free, Pro and Team plans, required reviewers and wait timers are available only for public repositories; private repositories need Enterprise.

## Sources
- Asked in: https://github.com/bregman-arie/devops-exercises/blob/master/topics/cicd/README.md
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idenvironment
- https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments#required-reviewers
- https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments#wait-timer
- https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments#deployment-branches-and-tags
- https://docs.github.com/en/actions/reference/limits
