# 09: Self-test CLI

**What to build:** Claude (as author) runs one command to prove a Lab works before the Learner sees it. The command rejects Labs that are unsolvable or unfairly checked.

Source: [the MVP spec](../../devops-trainer-mvp/spec.md).

**Blocked by:** 03 (Check a Lab and pass it)

**Status:** done

- [x] The CLI tests one Lab or every Lab, each in a fresh sandbox
- [x] Steps that decide pass or fail: (1) `lab.yaml` passes the schema and every `editorFiles` entry exists after setup; (2) setup exits 0 within its timeout; (3) the check on the untouched state has no check error, every line is valid, and at least one criterion fails; (4) after applying the Solution (the overlay folder over `/lab`, then `solution.sh` if present) every criterion passes, with the same set of criterion ids as step 3; (5) a second check on the solved state still passes
- [x] Step 6, warnings only: linters run on the Solution files
- [x] It writes a committed `selftest.json` with `{passed, ranAt, contentHash, warnings}`; the hash covers every file in the Lab folder
- [x] `docker-shrink-image` gets a Solution folder and passes
- [x] Tests: broken fixture Labs are each rejected (the untouched state passes, the Solution fails, malformed output, criterion ids change between runs, a check that fails on a second run, a schema error), and a good fixture Lab passes

## Comments

**2026-12-13, Claude:** Done. `npm run selftest [lab-id]` (CONTENT_DIR defaults to `tracks`, SANDBOX_ISOLATION=privileged is honoured); exit 0 when all pass, 1 on any failure, 2 for an unknown id. Run it on the host, not in the app container: the container mounts `tracks` read-only.
- `server/selftest.ts`: steps 1 to 6; it lints every file under `solution/` and records any linter error as a warning.
- `server/content.ts`: `loadLab` (one folder, or the reason it is invalid), `labDirs`, and `contentHash` (sha256 over path, size and bytes of every file except `selftest.json`). Ticket 10 should reuse `contentHash`.
- `server/attempts.ts`: `setupLab`, `runCheck` and `runScript` extracted, so self-test runs exactly what an Attempt runs.
- The broken fixtures live in `server/fixtures/selftest/` so the app tests' Lab list is unchanged. The tests copy fixtures to a temp dir, so no `selftest.json` is written into the repo by tests.
- Open: the hash leaves out the Example App for `exampleApp: true` Labs (marked `shortcut:` in `contentHash`); add it in ticket 15. A failed run's reason is printed only; it is not stored in `selftest.json`.
