# Secrets into a reusable workflow: inherit vs explicit

`/lab` is the Example App's repo (`app/`). On a `v*` tag, `.github/workflows/release.yml` calls the reusable workflow `.github/workflows/publish.yml`, which builds the app's image and pushes it to the org's registry, `registry.example-org.com`, with the repository secret `REGISTRY_TOKEN`, and a copy to `ghcr.io` with the job's own token.

Two things are wrong:

- `release.yml` calls it with `secrets: inherit`, so `publish.yml`, and every action it runs, can read every secret `release.yml` can: the repo's, the org's and the environment's
- the push fails: `publish.yml` reads the registry host from `env.REGISTRY`, which `release.yml` sets in its workflow-level `env:`

And the calling job sets no `permissions:`, so the callee's token gets the repository default.

Pass the callee only what it needs:

- `publish.yml` declares a required secret `registry_token` and a string input `registry`, and uses them
- `release.yml` passes exactly those: `registry_token` from `secrets.REGISTRY_TOKEN`, and `registry` with the host
- the calling job gets `contents: read` (checkout) and `packages: write` (the `ghcr.io` push), and nothing else

Nothing here runs on GitHub: the check reads your workflows and never runs them. It passes when:

- actionlint reports no problems, including its checks of the call against `publish.yml`'s inputs and secrets
- no job passes `secrets: inherit`
- `publish.yml` declares `registry_token` (required) and `registry` (string), and reads `secrets.registry_token`
- the calling job passes exactly the secret `registry_token`, from `secrets.REGISTRY_TOKEN`, and exactly the input `registry`
- `publish.yml` no longer reads `env.REGISTRY`, and reads `inputs.registry`
- the calling job's permissions are exactly `contents: read` and `packages: write`

Run `actionlint` in the terminal to lint both workflows and the call between them, then press **Check**.
