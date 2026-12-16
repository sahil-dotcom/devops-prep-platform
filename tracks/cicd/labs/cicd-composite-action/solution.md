A composite action bundles steps into one `uses:`. Its `action.yml` needs `name`, `description` and `runs`; `runs.using: composite` with `runs.steps` makes the steps run inside the calling job, on its runner, in its workspace, so `app/requirements.txt` is found as before.

Two rules differ from a job's steps. Every `run:` step must set `shell:`, as a composite action has no default shell. And inputs are read from the `inputs` context: `python-version` with `required: false` and `default: "3.12"` lets most jobs write just `uses: ./.github/actions/setup-app`, while one that needs another version passes `with: {python-version: "3.13"}`. Quote the default: YAML reads `3.10` unquoted as the number 3.1.

`./.github/actions/setup-app` is read from the job's workspace, so `actions/checkout` must stay first in every job: before it the action's files are not on the runner.

A composite action shares steps within a job. To share whole jobs, with their own `runs-on`, permissions and secrets, use a reusable workflow; a later Lab covers that.
