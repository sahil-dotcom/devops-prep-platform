# Charting decisions: scope, stack, validation, grading, content

Type: grilling
Status: resolved

## Question

What are the destination, scope and baseline technical choices that every later ticket builds on?

## Answer

Settled with the Learner in the charting session (2026-12-12):

- **Destination**: an MVP spec (stack, architecture, ordered roadmap) handed to `/to-spec`. Building happens after the map, not inside it.
- **Single Learner**: no auth, no multi-user hosting, progress stored locally.
- **MVP scope**: the app shell plus the **Docker Track end to end** (editor, sandbox, at least one Break-and-fix Lab, Interview Questions). Other Tracks follow after the MVP.
- **Sandbox direction**: real `git`/`docker` in a throwaway per-Lab container with its own Docker engine; never the host's Docker socket. Viability is confirmed by the prototype ticket.
- **Validation**: real linters on the backend (hadolint, actionlint plus the GitLab CI schema, `terraform validate` plus tflint, trivy/checkov), debounced as the Learner types. Monaco does syntax highlighting and schema autocomplete only. Validation results and Lab check results share one data shape.
- **Interview grading (MVP)**: rubric key points, then a model answer is revealed, then the Learner scores themselves. No LLM in the MVP.
- **Stack**: TypeScript throughout. React, Vite, Monaco and xterm.js on the frontend; Node with Fastify, dockerode and WebSocket on the backend; SQLite for progress; one `docker compose up` to run it.
- **Content**: files in the repo, one folder per Lab (`lab.md`, `lab.yaml`, `setup.sh`, `check.sh`, hidden `solution.md`).
- **Authorship**: Claude drafts Labs and Interview Questions; the app hides the check and solution until the Learner passes or gives up.
- **Machine**: 16 GB host. WSL will get 8 GB and 4 CPUs.
