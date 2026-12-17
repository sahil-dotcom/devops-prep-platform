---
id: cicd-schedule-and-dispatch
track: cicd
level: intermediate
title: Add a nightly security scan and a manual "deploy this tag" button
---
The team wants two things: a security scan that runs every night, and a button in the Actions tab that deploys a tag they type in. Write the triggers, and explain what still protects production when nobody opens a pull request.

## Key points
- `schedule` minimum interval is 5 minutes, UTC unless `timezone` is set, and runs the latest commit on the default branch.
- Scheduled runs can be delayed under load and are disabled after 60 days of inactivity in public repos.
- `workflow_dispatch` needs the file on the default branch; up to 25 inputs of type `boolean`, `choice`, `number`, `environment`, `string`.
- A scheduled or dispatched deploy job still waits for the environment's protection rules.
- Concurrency on the deploy prevents a dispatch racing the nightly job.

## Model answer
The scan uses `on: schedule` with a cron expression, for example `- cron: '17 2 * * *'`. Cron times are UTC unless the schedule sets a `timezone`, and the shortest interval allowed is every 5 minutes. A scheduled run always uses the latest commit on the default branch, so it scans what is on `main`, not a feature branch. Scheduled runs can start late when GitHub is under load, so nothing should depend on the exact minute. In a public repository the schedule is disabled after 60 days without repository activity, so a quiet repo can silently stop scanning; someone has to watch for that.

The button is `on: workflow_dispatch`, and the workflow file must be on the default branch for the button to appear. It takes up to 25 inputs, typed `boolean`, `choice`, `number`, `environment` or `string`:

```yaml
on:
  workflow_dispatch:
    inputs:
      tag:
        description: Tag to deploy
        type: string
        required: true
jobs:
  deploy:
    runs-on: ubuntu-latest
    environment: production
    concurrency: production-deploy
    steps:
      - uses: actions/checkout@v4
        with:
          ref: ${{ inputs.tag }}
```

The input is typed by a person, so it goes into `with:` or an `env:` variable, never straight into a `run:` script.

On protection: branch protection and rulesets guard what merges into a branch; they do not approve runs. A schedule or a dispatch does not bypass anything, because neither changes the code on `main`. What protects production is the environment. The `deploy` job references `production`, so a dispatched or scheduled run still waits for its required reviewers, wait timer and branch rules, exactly like a deploy after a merge.

The job-level `concurrency: production-deploy` with no `cancel-in-progress` makes a manual deploy queue behind any other deploy, such as a nightly one, instead of both running at once.

## Follow-ups
### The cron fired 20 minutes late. Bug?
No. Scheduled events can be delayed during periods of high load. A common practice, not stated in the docs, is to schedule at an odd minute rather than the top of the hour, when most schedules fire.

## Sources
- Asked in: https://alexyorke.github.io/beginning-ci-cd-book/chapters/common_github_actions_questions.html
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#onschedule
- https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#schedule
- https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#workflow_dispatch
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#onworkflow_dispatchinputs
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idenvironment
- https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/control-workflow-concurrency
