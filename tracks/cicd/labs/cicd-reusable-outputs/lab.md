# Get the image tag back from a reusable workflow

`/lab` is the Example App's repo (`app/`). On every push to `main`, `.github/workflows/ci.yml` calls the reusable workflow `.github/workflows/build.yml`, which tags the app's image with the first 12 characters of the commit SHA in a step with `id: tag`. Then `ci.yml`'s `deploy` job prints `Deploying example-app:`, with an empty tag: it reads `needs.build.outputs.tag`, which nothing ever set.

Get the tag from the step in `build.yml` to `deploy` in `ci.yml`:

- `build.yml`'s `build` job exposes the step's output as a job output `tag`
- `build.yml` declares a workflow output `image-tag` with that value
- `deploy` reads `needs.build.outputs.image-tag`

Nothing here runs on GitHub: the check reads your workflows and never runs them. It passes when:

- actionlint reports no problems, including an output name `deploy` reads that `build.yml` does not declare
- a job in `build.yml` has an output `tag` from an output of one of its own steps (`steps.<id>.outputs.<name>`)
- `on.workflow_call.outputs.image-tag.value` is that job's `outputs.tag`
- `deploy` needs `build` and reads `needs.build.outputs.image-tag`

Run `actionlint` in the terminal to lint both workflows and the call between them, then press **Check**.
