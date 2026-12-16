# Map: DevOps interview prep platform MVP

Label: wayfinder:map
Status: complete (2026-12-12): every ticket is resolved and the way to the spec is clear. Spec written: [spec.md](spec.md) (ready-for-agent).

## Destination

An MVP spec, covering the stack, the architecture and an ordered module-by-module roadmap, for a locally hosted single-Learner platform with the **Docker Track working end to end**. It is ready to hand to `/to-spec`.

## Notes

- Domain: a DevOps training platform. Vocabulary is in `GLOSSARY.md` (Track, Level, Lab, Break-and-fix Lab, Interview Question, Learner). Use those terms.
- Grilling and prototype tickets are HITL: the Learner answers for themselves.
- Hard constraints: runs 100% locally under WSL2/Ubuntu 24.04 via Docker Compose; no paid cloud in the MVP (the Terraform Track, after the MVP, uses a real AWS account; see the Further Notes in [spec.md](spec.md)); 16 GB host with 8 GB for WSL.
- Every session: call the Skill tool for "grilling" and "domain-modeling" on grilling tickets; record ADRs only for hard-to-reverse trade-offs (the sandbox choice is the likely first).
- Research findings live in `.scratch/devops-trainer-mvp/research/`. The folder is not a git repo yet, so they are files there rather than `research/*` branches.

## Decisions so far

- [Charting decisions: scope, stack, validation, grading, content](issues/01-charting-decisions.md): MVP is the Docker Track end to end, for one Learner; TypeScript with React, Monaco, xterm.js, Fastify and SQLite; real linters on the backend; rubric grading without an LLM; content as files in the repo, written by Claude.

- [Research: Docker-in-Docker isolation options on WSL2](issues/03-sandbox-isolation-options.md): Sysbox first, privileged dind as a fallback behind a flag, rootless dind skipped; a shared `registry:2` pull-through cache for images.

- [Raise WSL to 8 GB / 4 CPUs and record the budget](issues/02-raise-wsl-resources.md): 4 CPUs and about 7.8 GiB RAM; Docker 29.10 on cgroup v2 with systemd; Sysbox not installed yet.

- [Research: linter toolchain and Monaco language support](issues/04-linter-toolchain.md): hadolint, actionlint, ajv schemas, terraform validate and tflint as fast binaries inside the backend for type-ahead checks; trivy and checkov on demand; pin monaco-editor 0.54.x for monaco-yaml.

- [Prototype: per-Lab Docker-in-Docker sandbox behind a browser terminal](issues/05-sandbox-prototype.md): Sysbox per Lab attempt (ADR 0001), about 8 s to a prompt and 150 MiB peak; files go in as a tar stream over exec; the Learner accepted the terminal feel and the reset and check times.

- [Grilling: Lab lifecycle and the check contract](issues/06-lab-lifecycle-contract.md): Attempt states Starting, Active, Passed, Gave up, with reset inside an Attempt; one sandbox at a time; `/lab` in the sandbox is the source of truth for files; `check.sh` prints one JSON line per criterion; `lab.yaml` fields fixed.

- [Grilling: learning path and progress model](issues/08-learning-path-progress.md): everything open with a Next up pointer and no locks; a Level is complete when all its Labs are passed; only raw Attempts and Interview answers are stored; a Review list flags weak spots until they are cleared.

- [Grilling: Interview Question rubric format and feedback](issues/09-interview-rubric-format.md): one markdown file per Interview Question; the Learner ticks Key points by hand before the Model answer is revealed; score is ticked ÷ total; under 60% on the latest answer puts it on the Review list; it can show the Learner's own Lab file.

- [Prototype: Lab view layout](issues/11-lab-view-layout.md): the IDE layout, with instructions and hints on the left, the editor over the terminal in the centre, results on the right and the actions in the header.

- [Grilling: how Claude-drafted Labs are tested before the Learner sees them](issues/12-lab-self-test.md): a `solution/` overlay plus optional `solution.sh`; an on-demand `lab:test` CLI checks that setup fails the check and the Solution passes twice; a committed `selftest.json` with a content hash; unverified Labs and malformed Interview Questions are hidden everywhere; past Attempts stand.

- [Grilling: Docker Track MVP syllabus](issues/07-docker-track-syllabus.md): 9 Labs (3 per Level; Break-and-fix 1, 1, 2) from first Dockerfile to OOM restarts; 9 Interview Questions, 6 linked to Labs; the Example App is Flask with gunicorn and Postgres.

- [Preload the Docker Track's images and measure offline Lab times](issues/13-offline-image-preload.md): the mirror holds every Docker Hub image the Track needs (674 MB); the Example App vendors its wheels; no distroless; setup pulls base images (up to 83 s), checks run 15-75 s offline.

- [Grilling: MVP architecture and build roadmap](issues/10-mvp-roadmap.md): two Compose services (`app` holding the Docker socket per ADR 0002, `hubmirror`); hadolint plus the Compose schema only; HTTP plus one terminal WebSocket; eight slices from skeleton to content; Tracks after the MVP go Git, Terraform, CI/CD, Vault.

## Not yet specified

- Nothing: the map is complete.

## Out of scope

- Multi-user, authentication, hosting for others: ruled out at charting, single Learner only.
- Detailed design of the Git, Terraform (on a real AWS account, decided 2026-12-14), Vault and CI/CD Tracks: each gets its own effort after the MVP. The roadmap ticket only orders them coarsely.
- LLM-graded Interview feedback (local Ollama): deferred past the MVP. Rubrics first.
- Paid cloud services of any kind in the MVP. The Terraform Track, after the MVP, is the one planned exception: a real AWS account, free-tier services only.
- Timed interview-pressure mode for Senior Break-and-fix Labs: ruled out in the Lab lifecycle ticket; the MVP records time without limits.
- Spaced repetition: ruled out in the learning path ticket; the Review list covers weak spots for the MVP.
