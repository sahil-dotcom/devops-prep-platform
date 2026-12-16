# 19: Docker Track Interview Questions

**What to build:** The Learner can answer the nine Docker Track Interview Questions from the syllabus, three per Level, six linked to their Labs.

Source: [the MVP spec](../../devops-trainer-mvp/spec.md).

**Blocked by:** 13 (Answer an Interview Question), 16 (Beginner Labs), 17 (Intermediate Labs), 18 (Senior Labs)

**Status:** done

- [x] Beginner: your Dockerfile line by line (`docker-first-dockerfile`, Dockerfile); a named volume and a user-defined network vs a bind mount and the default bridge (`docker-app-and-db`, no file); containers vs virtual machines (standalone)
- [x] Intermediate: why order matters in a Dockerfile (`docker-layer-caching`, Dockerfile); why multi-stage and what distroless or scratch costs (`docker-shrink-image`, Dockerfile); when Compose stops being enough, with Follow-ups covering the startup race (standalone)
- [x] Senior: keeping secrets out of images and proving it (`docker-harden-image`, Dockerfile); PID 1's job and why a shell breaks it, with Follow-ups covering OOM and exit 137 (`docker-graceful-shutdown`, Dockerfile); patching every service after a base-image CVE (standalone)
- [x] Each has a prompt, Key points, a Model answer and Follow-ups with short answers
- [x] All nine pass the structural check at startup, and every `fromLab` link resolves

## Comments

**2026-12-13, Claude:** Done. Nine files in `tracks/docker/interview/`, each with a prompt, 7 or 8 Key points, a Model answer and 4 Follow-ups:
- Beginner: `docker-dockerfile-walkthrough` (`docker-first-dockerfile` / `Dockerfile`), `docker-volumes-and-networks` (`docker-app-and-db`, no file), `docker-containers-vs-vms`.
- Intermediate: `docker-layer-order` (`docker-layer-caching` / `Dockerfile`), `docker-multi-stage` (`docker-shrink-image` / `Dockerfile`), `docker-compose-limits` (Follow-ups cover the startup race).
- Senior: `docker-secrets-in-images` (`docker-harden-image` / `Dockerfile`), `docker-pid-1` (`docker-graceful-shutdown` / `Dockerfile`; Follow-ups cover exit 137 and the OOM Lab's killed workers), `docker-base-image-cve`.
- A new test in `server/questions.test.ts` loads the real `tracks/` and fails on any structural warning, checks 3 per Level and 6 linked.
- Within a Level, questions are listed in id order, not syllabus order. The loader does that, and the ticket does not ask for an order.
