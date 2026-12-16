# Linter toolchain and Monaco language support

**The question:** for backend validation of Dockerfiles, GitHub Actions and GitLab CI YAML, and Terraform HCL, what are the current version, machine-readable output, run time on a small file, and size of hadolint, actionlint, the GitLab CI JSON schema, `terraform validate`, tflint, trivy (config and image) and checkov? Which are fast enough for type-ahead (under about 1 s), and which must run only on demand? In the browser, which Monaco packages cover Dockerfile, HCL and YAML with a JSON schema, and do they work with Vite?

Researched 2026-12-12. Versions come from the GitHub releases API and the npm registry. Run times and output shapes were measured locally on this host (WSL2, 4 CPUs, 7.8 GiB) using official images. Items marked **[unverified]** have no primary source or measurement behind them.

---

## TL;DR

1. **Type-ahead (debounced, about 300 to 500 ms):** hadolint, actionlint (with `-shellcheck= -pyflakes=`), the GitLab CI schema via ajv inside Fastify, tflint (bundled Terraform ruleset only), and `terraform validate` **only when the Lab's providers are small** (for example `null`). With the AWS provider, validate takes about 3 s.
2. **On demand only (a "Check" button and at grading):** trivy config, trivy image, checkov, and `terraform validate` whenever a large provider schema such as AWS is loaded.
3. **Never use `docker run` per keystroke.** On this host, a cold `docker run --rm alpine true` took 17 to 22 s under load (another dind Lab was running, with a load average of 5). Even unloaded it is far above the budget. Instead, bake the static binaries into the backend image, or keep one long-lived linter container and call it with `docker exec`. `docker exec` overhead measured about 70 ms.
4. **Browser:** pin `monaco-editor` **0.54.x**, because `monaco-yaml` does not work with 0.55 and later yet (details in section 3). Monaco ships Monarch highlighting for `dockerfile`, `hcl` and `yaml`. Add `monaco-yaml` 5.5.1 for schema validation, completion and hover, using SchemaStore's GitHub Workflow schema and GitLab's `ci.json`, bundled locally. Optionally add `dockerfile-language-service` 0.16.1 for in-browser Dockerfile diagnostics. No maintained in-browser HCL validator was found, so HCL diagnostics come from the backend. All of this works with Vite through `?worker` imports, with no plugin.

---

## 1. Backend tools

Times are wall clock, measured with `docker exec` into an already-running container, three runs each (first, second, third). Subtract about 70 ms of `docker exec` overhead, measured with `docker exec <c> true`, to get the tool's own time. The first run often pays a one-off cost (cache warm-up or a download).

| Tool | Version (release date) | Machine-readable output, with position | Measured on a small file | Image size (local `docker image inspect`) |
| --- | --- | --- | --- | --- |
| hadolint | v2.16.1 (2026-12-07) | `-f json`: `line`, `column`, `code`, `level`, `message`. `-f sarif`: `startLine/startColumn/endLine/endColumn`, but columns are always 1 (line granularity only). Also checkstyle, codeclimate, gitlab_codeclimate, gnu, sonarqube, junit ([README][hadolint]). Accepts stdin (`-`). | 117 / 100 / 93 ms | `hadolint/hadolint:v2.16.1` 56.7 MB; `-alpine` 65.1 MB |
| actionlint | 1.7.12 (2026-03-30) | `-format '{{json .}}'` gives `message`, `filepath`, `line`, `column`, `end_column`, `kind`, `snippet` (verified). SARIF only via the template in `testdata/format/sarif_template.txt` ([usage][al-usage]). Accepts stdin (`-`), but see the reusable-workflow caveat under the wiring suggestion. | With shellcheck and pyflakes: 894 / 116 / 94 ms. With `-shellcheck= -pyflakes=`: 71 / 69 / 95 ms | `rhysd/actionlint:1.7.12` 72.4 MB (includes shellcheck and pyflakes) |
| GitLab CI JSON schema | GitLab `master` `app/assets/javascripts/editor/schema/ci.json`, draft-07, 130 KB. SchemaStore points to the `gitlab-foss` copy ([SchemaStore catalog][ss]) | Not a tool: ajv errors carry `instancePath` (a JSON pointer) and no line. Map them to a line and column with `yaml`'s `parseDocument` and `LineCounter` **[unverified: mapping code not written yet]** | ajv@8.20 with `strict:false`: compile 296 ms (once, at startup), validate 21 ms | npm only (ajv and yaml); no image |
| `terraform validate` | v1.17.3 (2026-12-02) | `-json`: `valid`, `error_count`, `warning_count`, `diagnostics[]` with `severity`, `summary`, `detail`, and `range.start/end` `{line, column, byte}`. Columns are 1-based, counted in Unicode characters ([docs][tfv]); verified. Needs `terraform init -backend=false` first ([docs][tfv]). | Syntax error, no providers: 132 / 96 / 105 ms. `null` provider: 165 / 168 / 171 ms. `aws` provider: 5189 / 2943 / 2946 ms | `hashicorp/terraform:1.17.3` 158 MB. `init` of the AWS provider took 87 s and 794 MB of `.terraform`; the null provider is 17 MB |
| tflint | v0.66.0 (2026-11-08), bundled ruleset terraform 0.17.0 | `--format=json`: `issues[].rule{name,severity,link}`, `message`, `range.start/end {line,column}` (verified). Also sarif, checkstyle, junit, compact ([README][tflint]). AWS/Azure/GCP rulesets are separate plugins installed with `tflint --init` | 1300 / 139 / 127 ms | `ghcr.io/terraform-linters/tflint:v0.66.0` 88.5 MB |
| trivy config | v0.77.0 (2026-12-01) | `--format json`: `Results[].Misconfigurations[]` with `ID`, `Title`, `CauseMetadata.StartLine/EndLine` and no column (verified). `--format sarif`: columns are 1/1, line granularity only. Also table, template, SBOM ([reporting][trivy-rep]) | Dockerfile: 6458 (first run downloads the checks bundle) / 1036 / 1199 ms. Terraform dir: 1122 / 1048 / 1329 ms | `aquasec/trivy:0.77.0` 207 MB, plus a 3 MB checks cache |
| trivy image | v0.77.0 | Same JSON and SARIF shapes; vulnerabilities, not source positions | First run 87 s (DB download). `alpine:3` from a `docker save` tarball with `--skip-db-update`: 310 / 210 / 225 ms. Larger images: **[unverified]** (likely seconds) | Same image, plus a **1.9 GB** vulnerability DB in `/root/.cache/trivy/db` |
| checkov | 3.4.14 (2026-12-01) | `-o json`: `results.failed_checks[]` with `check_id`, `check_name`, `file_line_range: [start, end]` and no column (verified). Also sarif, junitxml, gitlab_sast, cyclonedx, csv ([CLI ref][checkov]). Frameworks include dockerfile, terraform, github_actions, gitlab_ci | Dockerfile: 29294 (first) / 2360 / 2033 ms. Terraform: 2362 / 2021 / 935 ms. GitHub Actions: 2112 / 2194 / 2095 ms. All with `--skip-download` | `bridgecrew/checkov:3.4.14` 561 MB |

### What the fixtures caught (sanity check)

- hadolint flagged `:latest` (DL3007), the apt list cleanup (DL3009), unpinned apt packages (DL3008), and so on, all with line numbers.
- actionlint flagged the script injection through `github.event.head_commit.message` at line 7, columns 24 to 55. It did **not** flag the `node-versio` input typo on `actions/setup-node@v4` **[not reproduced 2026-12-14: in a re-test with actionlint 1.7.12, `node-versio` on `actions/setup-node@v4` was flagged, both from a file and from stdin, with and without a `.git` folder; the original result may have come from a different ref or file]**.
- The GitLab schema caught the `artifact:` typo ("must NOT have additional properties"). It did **not** catch `stage: biuld` (an undeclared stage). That is a semantic check the JSON schema cannot do, so it needs a small custom rule.
- `terraform validate` caught `var.nme`. tflint caught the unused `variable "name"` and the missing `required_version`.

### Caveats

- ajv logs "unknown format" warnings for `date-time`, `uri`, `uri-reference` and `regex` in GitLab's schema. Add `ajv-formats`, or set `validateFormats: false`.
- `terraform validate` needs an initialized directory. For type-ahead, pre-run `terraform init` once per Lab at Lab creation, with a shared plugin cache (`TF_PLUGIN_CACHE_DIR`), and validate a copy of the editor buffer. Terraform may print non-JSON on early failures, so treat that as a generic error ([docs][tfv]).
- trivy config and image both need network on the first run (the checks bundle from a registry, and the vulnerability DB). For offline use, pre-warm the cache volume and pass `--skip-db-update` and `--skip-check-update` **[skip-check-update flag name unverified against v0.77 docs]**.
- The run times above were taken with another dind Lab running (load average 3 to 5 on 4 CPUs), so treat them as upper-ish bounds.

## 2. Type-ahead vs on demand

| Type-ahead (tool time well under 1 s once warm) | On demand only |
| --- | --- |
| hadolint (about 30 ms) | trivy config (about 1 s warm, 6 s cold, plus a network dependency) |
| actionlint with `-shellcheck= -pyflakes=` (about 0 to 30 ms). Run the full version, with shellcheck, on demand | trivy image (seconds to minutes, 1.9 GB DB, needs a built image) |
| GitLab CI schema through ajv in-process (about 20 ms), or fully in the browser through monaco-yaml | checkov (2 s warm, 29 s cold, 561 MB image) |
| tflint, bundled ruleset (about 60 ms warm) | `terraform validate` with large providers such as AWS (about 3 s) |
| `terraform validate` with no or small providers (about 30 to 100 ms) | `terraform plan` (anything that needs LocalStack) |

Wiring suggestion **[design inference, not sourced]:** put the hadolint, actionlint, terraform and tflint static binaries into the Fastify image, or into one long-lived `linters` Compose service, and call them through `execFile` with the buffer on stdin or in a tmpfs file. Run trivy and checkov as one-shot containers with cache volumes, behind a "Run security scan" button and the grader.

**actionlint and reusable workflows [measured 2026-12-14, actionlint 1.7.12]:** the caller-side checks of a local reusable workflow (missing or undefined inputs and secrets, `needs.<job>.outputs` names) run only when all three hold: the working directory has a `.git` folder (an empty one is enough), the callee file exists on disk at the path the caller names (`./.github/workflows/x.yml`), and actionlint gets the caller either as that file path or on stdin with `-stdin-filename .github/workflows/<caller>.yml`. Bare stdin (`-`) and a lone file in a tmpfs folder never ran them, with or without `.git`; with no `.git` they were skipped in every mode, with exit 0 and no warning. So for GitHub Actions the editor should write the Learner's current version of every workflow and local action file of the Lab (including unsaved buffers) into a scratch folder that holds an empty `.git`, then run actionlint with `-stdin-filename` (or the file path) from that folder. Otherwise the editor shows no markers for a broken caller while the grader fails it. The CI/CD research note applies the same `mkdir .git` in the Lab grader (`.scratch/cicd-track/research/cicd-research.md`, Part 3 and Part 4 (a)).

## 3. Browser (Monaco)

| Need | Package (version) | Notes |
| --- | --- | --- |
| Editor core | `monaco-editor`: latest is 0.58.0 (2026-11-23), but **pin 0.54.x** | Built-in Monarch tokenizers exist for `dockerfile`, `hcl` and `yaml` (`src/languages/definitions/{dockerfile,hcl,yaml}` in the [repo][monaco-langs]). Highlighting only, no diagnostics. |
| React wrapper | `@monaco-editor/react` 4.7.0 | **Loads Monaco from a CDN by default.** For an offline local app, call `loader.config({ monaco })` with the npm `monaco-editor` (supported since 4.4.0). Its README has a Vite section on `?worker` imports ([README][monaco-react]). |
| YAML with JSON schema | `monaco-yaml` 5.5.1 (peer `monaco-editor >=0.36`, but its own dev dependency is `^0.54.0`) | **Not compatible with monaco-editor 0.55 or later:** 0.55 changed `createWebWorker` to require a Worker instance, which breaks `monaco-worker-manager`. That issue is still open ([monaco-worker-manager#3][mwm3]); the community fix PR was closed unmerged ([monaco-yaml#282][my282]). There are also type mismatches with `@monaco-editor/react`'s `editor.api` types ([#281][my281]). `configureMonacoYaml(monaco, { schemas: [{ uri, fileMatch, schema }] , enableSchemaRequest })` provides validation, completion, hover and formatting. Only one configured instance at a time. On Vite, create `yaml.worker.js` that imports `monaco-yaml/yaml.worker.js`, import it with `?worker`, and return it from `getWorker` for label `yaml` ([README][monaco-yaml]). Works with `@monaco-editor/react` from 5.0.0. |
| Schemas | SchemaStore `github-workflow.json`, `github-action.json`, `compose-spec.json`; GitLab `ci.json` ([catalog][ss]) | Vendor them into the repo and pass them inline, so there is no network at runtime. Each inline schema `uri` must still look like a URL ending in a file name, or monaco-yaml tries to fetch it ([README][monaco-yaml]). |
| Dockerfile diagnostics | `dockerfile-language-service` 0.16.1 (published 2025-10-15) | Pure JS. The README says it can run in the browser and links a Monaco demo ([README][dls]). You wire `validate()` to `monaco.editor.setModelMarkers` yourself. Vite bundling: **[unverified]**. Optional, since hadolint covers this on the backend. |
| HCL diagnostics | None found | No maintained Monaco HCL language-service package was found on npm (`monaco-hcl` does not exist). The heavier route is `terraform-ls`, a Go binary, served from the backend through `monaco-languageclient` 11.1.0 and `@codingame/monaco-vscode-api` 41.0.0 over WebSocket **[unverified fit; not tried]**. For the MVP, use backend `terraform validate` and tflint markers. |

**Vite:** Monaco's ESM guide says Vite needs no plugin. You implement `MonacoEnvironment.getWorker` (not `getWorkerUrl`) with `?worker` imports ([integrate-esm][monaco-esm]). `vite-plugin-monaco-editor` 1.1.0 exists but is not needed. With 0.54.x the `?worker` and `getWorker` pattern above applies. Vite + 0.54 + monaco-yaml was not built here, so it is **[unverified locally]**.

---

[hadolint]: https://github.com/hadolint/hadolint
[al-usage]: https://github.com/rhysd/actionlint/blob/main/docs/usage.md
[ss]: https://www.schemastore.org/api/json/catalog.json
[tfv]: https://developer.hashicorp.com/terraform/cli/commands/validate
[tflint]: https://github.com/terraform-linters/tflint
[trivy-rep]: https://trivy.dev/latest/docs/configuration/reporting/
[checkov]: https://www.checkov.io/2.Basics/CLI%20Command%20Reference.html
[monaco-langs]: https://github.com/microsoft/monaco-editor/tree/main/src/languages/definitions
[monaco-react]: https://github.com/suren-atoyan/monaco-react
[monaco-yaml]: https://github.com/remcohaszing/monaco-yaml
[dls]: https://github.com/rcjsuen/dockerfile-language-service
[mwm3]: https://github.com/remcohaszing/monaco-worker-manager/issues/3
[my282]: https://github.com/remcohaszing/monaco-yaml/pull/282
[my281]: https://github.com/remcohaszing/monaco-yaml/issues/281
[monaco-esm]: https://github.com/microsoft/monaco-editor/blob/main/docs/integrate-esm.md

Versions: GitHub `releases/latest` API and `registry.npmjs.org/<pkg>/latest`, queried 2026-12-12. GitLab schema: <https://gitlab.com/gitlab-org/gitlab/-/raw/master/app/assets/javascripts/editor/schema/ci.json>
