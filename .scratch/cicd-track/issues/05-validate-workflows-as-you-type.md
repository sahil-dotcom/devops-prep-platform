# 05: Validate workflows as you type

**What to build:** While the Learner edits a workflow file, actionlint findings appear as editor markers and in the results list, including problems between a caller and a local reusable workflow or composite action open in another tab. Workflow and `action.yml` files get autocomplete and hover help.

Source: [the CI/CD Track spec](../spec.md), "Validation as you type" and stories 3 to 6; [linter-toolchain.md](../../devops-trainer-mvp/research/linter-toolchain.md), "actionlint and reusable workflows".

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] actionlint 1.7.12 is a static binary in the app image, called directly like hadolint, never through `docker run`
- [ ] The validate request takes an optional list of the Lab's other editor files with their current contents. The editor sends every editor tab's current buffer, unsaved ones included, when validating a workflow
- [ ] A file under `.github/workflows/` with a `.yml` or `.yaml` extension is linted in a fresh temporary folder that holds an empty `.git` and the other files, with `-shellcheck= -pyflakes=`. Findings map to `Result` lines for that file; messages show repo paths, never the temporary folder; the folder is deleted afterwards. The request still never touches the sandbox
- [ ] An `action.yml` gets no findings of its own; editing one revalidates the open workflow tabs, since actionlint reports a broken local action on the calling workflow's `uses:` line
- [ ] SchemaStore's workflow and action schemas are vendored and wired into `monaco-yaml` for completion and hover only, with validation off, as for Compose
- [ ] API tests: an expression error gets a `Result` with its line; a caller missing a required input of a local callee gets the finding only when the callee is sent with the request; a caller of a local composite action with an undefined input gets the finding on its `uses:` line; no message contains the temporary folder; an `action.yml` alone returns nothing
