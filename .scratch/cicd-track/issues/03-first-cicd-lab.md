# 03: First CI/CD Lab end to end

**What to build:** The Learner opens `cicd-first-workflow` in the browser, writes a CI workflow for the Example App, presses Check and passes. This is the first use of the shared grader library and the Example App.

Source: [the CI/CD Track spec](../spec.md), "Shared grader library", "Lab folder and script contract", "Example App", syllabus row 1; research Part 3, L1 and "Shared design".

**Blocked by:** 01, 02

**Status:** ready-for-agent

- [ ] The CI/CD Track appears with its title and Level order, listing the 12 Lab ids from the syllabus (ids not written yet are ignored, as for Docker)
- [ ] The Example App: a standard-library Python service with a `/health` handler, unit tests that pass with `python -m unittest discover -s app` in the sandbox, and a pinned `requirements.txt` that is never installed. No database
- [ ] The grader library's core, baked into the sandbox image: `result`, the `criterion` wrapper (an exception becomes a failing `Result`, so ids never change between runs), `load` (maps PyYAML's `True` key back to `on`), and `lint` (copies the Lab's `.github` into a temporary folder with an empty `.git`, runs actionlint with `-shellcheck= -pyflakes=` and JSON output, and rewrites temp-folder paths in messages to repo paths)
- [ ] The library's unit tests run during the image build, so a broken helper fails the build. They cover at least `on` loaded as `True`, and `lint` reporting a missing required input of a local reusable workflow from a folder that has no `.git` of its own
- [ ] `setup.sh` runs `git init -q` in `/lab` and is safe to rerun
- [ ] `cicd-first-workflow` (lab, Beginner) with `lint` first, then: runs on `pull_request` and on pushes to `main`; checkout is the first step; a step runs the unit tests; every job has a timeout of at most 30 minutes. Instructions, ordered hints, a Solution folder and `solution.md`
- [ ] It passes self-test and has its `selftest.json`
- [ ] Played once in the browser: Check shows each criterion, a broken workflow fails `lint` with file and line, and the Solution passes
