---
id: tf-testing-modules
track: terraform
level: intermediate
title: How do you test a module before teams use it?
fromLab: tf-write-a-test
file: tests/bucket.tftest.hcl
---
You maintain a module that builds S3 buckets with naming rules and versioning. How would you test it, fast in CI and without a cloud account? Your test file from the module-test Lab is shown alongside.

## Key points
- `terraform test` (GA in 1.6) runs `.tftest.hcl` files of `run` blocks with `assert { condition, error_message }`.
- `command = plan` makes a run unit-test-like; the default, `apply`, creates real resources and destroys them when the file ends, in reverse run order.
- `expect_failures` tests that a variable validation or a condition fails on bad input.
- `mock_provider` and `override_resource` (1.7) let apply runs work with no credentials.
- CI flags: `-junit-xml` (GA in 1.11), `-json`, `-filter`; test files live in the root or in `tests/`.
- Static checks still come first: `fmt -check`, `validate`, tflint.

## Model answer
With `terraform test`, in layers. A test file is a list of `run` blocks that run in order, each with `assert` blocks: a condition and an error message.

The fast layer is plan-only. A run with `command = plan` creates nothing, so it is quick and safe, and its asserts can check planned values that come from the configuration, such as versioning being `Enabled`. Negative tests matter as much: a run that passes a bad name with `expect_failures = [var.name]` passes only if the variable's validation rejects it. In the Lab those two runs, plus one apply run, were enough to catch both mutants the check made: a broken validation and versioning switched off.

An apply run, a run without `command`, creates real resources, lets the asserts read computed values such as the ARN, and destroys everything the file created at the end, in reverse order. That is the integration layer, run less often, with a dedicated account. For CI with no cloud account at all, `mock_provider` (1.7) fakes the provider, so apply runs work against made-up computed values. In the pipeline, `terraform test -junit-xml=results.xml` gives the CI system a report, after `fmt -check`, `validate` and tflint have passed.

## Follow-ups
### What is a gap of `command = plan` tests?
Computed attributes are unknown at plan time, so assertions on them need an apply run, or a mocked provider with `override_during = plan` (1.11).

### Does an apply run clean up if it fails halfway?
Terraform destroys what the file created when it finishes; a run that is killed can leave resources behind, which is why the Lab's teardown also deletes buckets by tag.

## Sources
- Asked in: https://cloudsoftsol.com/interview-questions/terraform-interview-questions-2026/ ; https://github.com/bregman-arie/devops-exercises/blob/master/topics/terraform/README.md
- https://developer.hashicorp.com/terraform/language/tests (`run`, `assert`, `command`, cleanup order, `expect_failures`)
- https://github.com/hashicorp/terraform/blob/v1.6/CHANGELOG.md
- https://github.com/hashicorp/terraform/blob/v1.7/CHANGELOG.md (`mock_provider`, `override_resource`)
- https://developer.hashicorp.com/terraform/cli/commands/test (`-junit-xml`, `-json`, `-filter`, `tests/`)
- https://github.com/hashicorp/terraform/blob/v1.11/CHANGELOG.md (`override_during`, `-junit-xml` GA)
