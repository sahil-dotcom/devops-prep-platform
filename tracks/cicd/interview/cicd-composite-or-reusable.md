---
id: cicd-composite-or-reusable
track: cicd
level: intermediate
title: Composite action or reusable workflow. Which one for a shared "setup and test" sequence?
fromLab: cicd-composite-action
file: .github/actions/setup-app/action.yml
---
Here is the composite action you extracted from three jobs. A colleague says it should have been a reusable workflow instead. Explain the difference and when you would pick each.

## Key points
- A composite action is `runs.using: composite` with steps; every `run` step needs `shell`; inputs come from the `inputs` context.
- A composite runs as one step inside the caller's job, on the caller's runner.
- A reusable workflow is called with `uses:` at job level and brings its own jobs and `runs-on`.
- Secrets must be passed to a reusable workflow explicitly or with `secrets: inherit`.
- The caller's workflow-level `env` does not reach the callee.
- Limits: ten levels, 50 unique reusable workflows per workflow file.

## Model answer
They share code at different levels.

My `setup-app` action is a composite action: an `action.yml` with `runs.using: composite` and a list of steps. It installs Python with `actions/setup-python@v5` and the requirements with two `run` steps, and each of those has `shell: bash` because a composite action has no default shell. The version comes in as an input with a default, read as `${{ inputs.python-version }}`. Each job calls it as one step, `uses: ./.github/actions/setup-app`, after `actions/checkout`, because a local action is read from the checked-out repo. It runs inside the caller's job, on the caller's runner, in the caller's workspace, so the job goes on to run its own test command on the environment the action set up.

A reusable workflow is a whole workflow with `on: workflow_call`. It is called with `uses:` at the job level, not as a step, and it brings its own jobs, each with its own `runs-on`. The caller cannot add steps to those jobs. Secrets do not flow in by themselves: the caller passes them by name or with `secrets: inherit`. The caller's workflow-level `env` does not reach the callee either. You can nest them up to ten levels and call at most 50 unique reusable workflows from one workflow file.

So: a sequence of steps that several jobs run before their own work, like this setup, is a composite action. A complete pipeline you want every repo to run the same way, with its own jobs, runners, permissions and environments, like "build, scan and publish an image", is a reusable workflow. Here the three jobs each run a different command after setup, so the composite is the right fit.

## Follow-ups
### Does `GITHUB_TOKEN` in a called workflow get the caller's permissions or the callee repo's?
The caller's: the `github` context belongs to the caller, and permissions can only be kept or reduced down the chain, never raised.

## Sources
- Asked in: https://alexyorke.github.io/beginning-ci-cd-book/chapters/common_github_actions_questions.html
- https://docs.github.com/en/actions/reference/workflows-and-actions/metadata-syntax#runs-for-composite-actions
- https://docs.github.com/en/actions/reference/workflows-and-actions/metadata-syntax#inputs
- https://docs.github.com/en/actions/how-tos/reuse-automations/reuse-workflows#calling-a-reusable-workflow
- https://docs.github.com/en/actions/reference/workflows-and-actions/reusable-workflows#supported-keywords-for-jobs-that-call-a-reusable-workflow
- https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idsecretsinherit
- https://docs.github.com/en/actions/reference/workflows-and-actions/reusable-workflows#limitations-of-reusable-workflows
- https://docs.github.com/en/actions/reference/workflows-and-actions/reusable-workflows
