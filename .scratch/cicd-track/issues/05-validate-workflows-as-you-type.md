# 05: Validate workflows as you type

**What to build:** While the Learner edits a workflow file, actionlint findings appear as editor markers and in the results list, including problems between a caller and a local reusable workflow or composite action open in another tab. Workflow and `action.yml` files get autocomplete and hover help.

Source: [the CI/CD Track spec](../spec.md), "Validation as you type" and stories 3 to 6; [linter-toolchain.md](../../devops-trainer-mvp/research/linter-toolchain.md), "actionlint and reusable workflows".

**Blocked by:** None (can start immediately)

**Status:** done

- [x] actionlint 1.7.12 is a static binary in the app image, called directly like hadolint, never through `docker run`
- [x] The validate request takes an optional list of the Lab's other editor files with their current contents. The editor sends every editor tab's current buffer, unsaved ones included, when validating a workflow
- [x] A file under `.github/workflows/` with a `.yml` or `.yaml` extension is linted in a fresh temporary folder that holds an empty `.git` and the other files, with `-shellcheck= -pyflakes=`. Findings map to `Result` lines for that file; messages show repo paths, never the temporary folder; the folder is deleted afterwards. The request still never touches the sandbox
- [x] An `action.yml` gets no findings of its own; editing one revalidates the open workflow tabs, since actionlint reports a broken local action on the calling workflow's `uses:` line
- [x] SchemaStore's workflow and action schemas are vendored and wired into `monaco-yaml` for completion and hover only, with validation off, as for Compose
- [x] API tests: an expression error gets a `Result` with its line; a caller missing a required input of a local callee gets the finding only when the callee is sent with the request; a caller of a local composite action with an undefined input gets the finding on its `uses:` line; no message contains the temporary folder; an `action.yml` alone returns nothing

**Note (2026-12-16):** an undefined input of a local composite action is reported on the `with:` key line, not on `uses:`; broken action metadata (for example a missing `description`) is reported on `uses:`. The API test covers both. A caller of a local reusable workflow that was not sent gets actionlint's "could not read reusable workflow file" finding, not the input checks.
