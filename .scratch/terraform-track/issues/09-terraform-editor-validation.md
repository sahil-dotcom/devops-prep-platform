# 09: Terraform validation as you type

**What to build:** `.tf` files are highlighted, and tflint problems show as the Learner types, in the shared results list.

Source: [the Terraform Track spec](../spec.md), "Validation as you type", story 9.

**Blocked by:** none

**Status:** done

- [x] tflint (v0.66.0 or later), with only its bundled Terraform ruleset, is a static binary in the app image, called like hadolint
- [x] `POST /api/validate` routes `.tf` files to tflint. JSON issues map to `Result` lines with line and column; an unparseable buffer gives one generic error
- [x] Monaco's built-in HCL highlighting for `.tf` and `.tfvars`
- [x] No `terraform validate` while typing
- [x] Tests: a buffer with an unused variable and no `required_version` returns two `Result` lines at the right lines; a clean buffer returns none

## Comments

- tflint reads a directory, not stdin: `server/validate.ts` writes the buffer into a temp dir per call and runs `tflint --format=json --force --call-module-type=none` there (without the last flag a `module` block with a local source is an error, because the module is not in the temp dir).
- Parse errors come back in tflint's `errors[]` with a range; the first one becomes the single `HCL syntax` result, at its line and column.
- HCL highlighting needed no code: Monaco's bundled `hcl` Monarch language is picked from the `.tf`/`.tfvars` extension because the editor creates models with no language.
- Known limit (`shortcut:` in `tflint()`): only the one buffer is linted, so `terraform_required_version` fires on every `main.tf` whose `required_version` lives in a non-editor `versions.tf`, and a variable declared in `variables.tf` but used in `main.tf` shows as unused (tf-fix-validate). Upgrade: send the Lab's other `.tf` files (or read them from the Lab's starting files) and lint them together, reporting only the edited file's findings.
- The host's `/usr/local/bin/tflint` is 0.56.0; tests ran with `TFLINT` pointing at the v0.66.0 binary copied out of the image.
