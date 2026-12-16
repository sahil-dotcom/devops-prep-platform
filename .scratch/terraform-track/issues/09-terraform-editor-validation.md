# 09: Terraform validation as you type

**What to build:** `.tf` files are highlighted, and tflint problems show as the Learner types, in the shared results list.

Source: [the Terraform Track spec](../spec.md), "Validation as you type", story 9.

**Blocked by:** none

**Status:** ready-for-agent

- [ ] tflint (v0.66.0 or later), with only its bundled Terraform ruleset, is a static binary in the app image, called like hadolint
- [ ] `POST /api/validate` routes `.tf` files to tflint. JSON issues map to `Result` lines with line and column; an unparseable buffer gives one generic error
- [ ] Monaco's built-in HCL highlighting for `.tf` and `.tfvars`
- [ ] No `terraform validate` while typing
- [ ] Tests: a buffer with an unused variable and no `required_version` returns two `Result` lines at the right lines; a clean buffer returns none
