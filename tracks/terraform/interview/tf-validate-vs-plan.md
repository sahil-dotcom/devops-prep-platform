---
id: tf-validate-vs-plan
track: terraform
level: beginner
title: CI runs validate and passes, but plan fails. Why?
fromLab: tf-fix-validate
file: main.tf
---
Your CI runs `terraform fmt -check` and `terraform validate`, both green, yet the first `plan` fails. What does each command check, and in what order should a pipeline run them? Your fixed `main.tf` from the validate Lab is shown alongside.

## Key points
- `fmt -check` checks formatting only: exit 0 when formatted, non-zero and a list of files otherwise; `-recursive` for subdirectories.
- `validate` checks syntax and internal consistency (names, types, references) but does not contact remote services such as remote state or provider APIs.
- `validate` needs an initialised directory; `init -backend=false` avoids touching the backend.
- `plan` calls provider APIs, reads state and evaluates variables, so credentials, missing values, unknown `for_each` keys and preconditions fail there.
- `validate -json` gives `valid`, `error_count` and `diagnostics[]` with line ranges, useful for annotations.

## Model answer
They check different things. `terraform fmt -check` only asks whether the files are in canonical format; it says nothing about meaning. `terraform validate` loads the configuration and checks it is internally consistent: valid syntax, known arguments, right types, references to things that exist. In the Lab that is what caught the undeclared variable, the string where a number belongs and the `for_each` over a list. But validate deliberately does not talk to anything remote: no provider API calls, no remote state.

`plan` is the first step that does. It configures the providers with real credentials, reads and refreshes state, evaluates every variable with its real value, works out `for_each` keys and checks preconditions. So a missing variable value in CI, expired credentials, a permissions error, a `for_each` key that depends on something only known after apply, or a precondition about the real world all pass validate and fail plan. That is expected, not a gap in validate.

The pipeline order is cheapest first: `fmt -check -recursive`, then `init` (with `-backend=false` for a pure lint job), then `validate`, then tests and a linter, then `plan` with real credentials. `validate -json` makes it easy to turn diagnostics into PR annotations.

## Follow-ups
### Where does tflint fit?
After validate. It adds rules that validate lacks, such as unused declarations, deprecated syntax and a missing `required_version` or `required_providers`, plus provider-specific rules through plugins.

### Can validate run without credentials?
Yes. After `terraform init -backend=false` it needs neither backend nor cloud credentials, which is why it suits pre-commit hooks and editors.

## Sources
- Asked in: https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/ ; https://github.com/bregman-arie/devops-exercises/blob/master/topics/terraform/README.md
- https://developer.hashicorp.com/terraform/cli/commands/fmt
- https://developer.hashicorp.com/terraform/cli/commands/validate (no remote services, needs init, `-json`)
- https://developer.hashicorp.com/terraform/cli/commands/init (`-backend=false`)
- https://developer.hashicorp.com/terraform/cli/commands/plan
- https://developer.hashicorp.com/terraform/language/expressions/custom-conditions (preconditions)
- https://github.com/terraform-linters/tflint
