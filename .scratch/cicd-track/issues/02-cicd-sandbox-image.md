# 02: CI/CD sandbox image

**What to build:** A CI/CD Attempt gets a sandbox whose terminal has `actionlint`, `python3` with PyYAML, and `git`. Docker and Git Labs still get the plain `docker:dind` sandbox.

Source: [the CI/CD Track spec](../spec.md), "CI/CD sandbox image".

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] The Track's sandbox image builds from the same `docker:dind` image the backend uses, with the classic builder (no BuildKit-only syntax), and adds actionlint 1.7.12 copied from `rhysd/actionlint:1.7.12`, plus Alpine's `python3`, `py3-yaml` and `git`
- [ ] The backend builds it when missing and picks it by Track id (`cicd`), as for Terraform. Content never names an image; the create options (Sysbox, 1 GB, 1 CPU, `labnet`) are unchanged
- [ ] Tests: a fixture Lab in a `cicd` fixture Track gets a sandbox where `actionlint -version`, `python3 -c 'import yaml'` and `git --version` succeed with no network
- [ ] Settle **[unverified]**: `py3-yaml` and `git` install cleanly on the dind image's Alpine (3.25 on 2026-12-14). Record the outcome in a comment in the Dockerfile
