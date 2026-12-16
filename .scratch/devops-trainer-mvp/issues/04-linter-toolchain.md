# Research: linter toolchain and Monaco language support

Type: research
Status: resolved

## Question

For backend validation of Dockerfiles, GitHub Actions and GitLab CI YAML, and Terraform HCL: for each of hadolint, actionlint, the GitLab CI JSON schema, `terraform validate`, tflint, trivy (config and image), and checkov, what are the current version, machine-readable output format (JSON/SARIF, with line and column), typical run time on a small file, and image or binary size? Which are fast enough for type-ahead validation (under about 1s), and which must run only on demand? In the browser: which Monaco packages give Dockerfile, HCL and YAML-with-JSON-schema support (for example monaco-yaml with SchemaStore), and do they work with Vite?

## Answer

Findings: [research/linter-toolchain.md](../research/linter-toolchain.md). Timings were measured on this machine.

- **Type-ahead (under 1s)**: hadolint (about 40 ms), actionlint (10 to 210 ms), JSON schemas for GitHub Actions and GitLab CI checked with ajv in Node (about 27 ms), `terraform validate -json` without providers (about 30 ms), tflint (120 to 400 ms).
- **On demand only**: `terraform validate` with the AWS provider (about 2 s), trivy config (about 0.9 s), trivy image (about 1 s once its 147 MiB database is downloaded, then works offline), checkov (6 to 8 s per container run).
- **Constraint**: starting a container for each check costs 3.5 to 7 s, so type-ahead tools must run as standalone binaries called from the Node backend (for example baked into the backend image), not as one container per check.
- **Location data**: hadolint, actionlint and terraform give line and column. trivy and checkov give lines only.
- **Browser**: monaco-editor highlights Dockerfile and HCL itself, with no validation. For YAML, `monaco-yaml` 5.5.1 with the SchemaStore GitHub workflow schema and a copy of GitLab's `ci.json` shipped in the app, since GitLab blocks fetching it cross-site.
- **Pin**: `monaco-editor` 0.54.x. `monaco-yaml` fails to build under Vite with 0.56 and later, and 0.55.1 has a reported runtime bug. Only the build was verified, not behaviour in a browser.

## Answer

See [research/linter-toolchain.md](../research/linter-toolchain.md).

- **Type-ahead set (debounced):** hadolint v2.16.1, actionlint 1.7.12 with `-shellcheck= -pyflakes=`, the GitLab `ci.json` schema through ajv, tflint v0.66.0 (bundled ruleset), and `terraform validate` 1.17.3 when providers are small. Each takes about 30 to 170 ms warm and emits JSON with line and column.
- **On-demand set:** trivy 0.77.0 config (about 1 s warm) and image (1.9 GB DB), checkov 3.4.14 (about 2 s warm, 561 MB image), full actionlint with shellcheck, and `terraform validate` with the AWS provider (about 3 s).
- **Never use `docker run` per keystroke:** it took 4 to 20 s on this loaded host. Bake the static binaries into the backend, or one long-lived linter service, and use `execFile` or `docker exec` (about 70 ms overhead).
- **Positions:** hadolint, actionlint, terraform and tflint give line and column. trivy and checkov give line ranges only. ajv gives JSON pointers, which need mapping to lines through `yaml`'s `LineCounter`.
- **Monaco:** pin `monaco-editor` 0.54.x, because `monaco-yaml` breaks on 0.55 and later (monaco-worker-manager#3 is still open). Monaco has built-in dockerfile, hcl and yaml highlighting. Add `monaco-yaml` 5.5.1 with vendored SchemaStore and GitLab schemas, optionally `dockerfile-language-service` 0.16.1. No browser HCL validator exists, so HCL markers come from the backend. Vite works with `?worker` imports and no plugin. `@monaco-editor/react` needs `loader.config({ monaco })` to avoid its CDN default.
