# 01: Content hash covers a Track's sandbox folder

**What to build:** Editing a Track's sandbox image folder (its Dockerfile, or anything else in it) makes every Lab of that Track stale until it passes self-test again. This holds for every Track that has its own sandbox image, today Terraform and soon CI/CD.

Source: [the CI/CD Track spec](../spec.md), "CI/CD sandbox image" (the content hash rule) and story 11. Terraform ticket 07 asks for the same rule for its own folder: whichever ticket lands first builds it generically and the other only checks it.

**Blocked by:** None (can start immediately)

**Status:** done

- [x] A Lab's content hash includes its Track's sandbox folder when the Track has its own image, and is unchanged for Tracks without one (Docker and Git Labs keep their current hashes, so their `selftest.json` stays valid)
- [x] The Track list with its own image is the one the sandbox code already uses, not a second copy
- [x] Tests: a fixture Lab in a fixture Track with its own sandbox folder goes stale when only a file in that folder changes; a fixture Lab in a Track without one does not change hash

**Done (2026-12-14):** `OWN_IMAGE` moved from `server/sandbox.ts` to `server/content.ts` (sandbox.ts imports it). `contentHash` adds `../../sandbox/` for those Tracks. Tests in `server/content.test.ts`. Not covered here: Terraform 07's `sweep.sh`.
