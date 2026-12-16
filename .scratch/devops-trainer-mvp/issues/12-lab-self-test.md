# Grilling: how Claude-drafted Labs are tested before the Learner sees them

Type: grilling
Status: resolved
Blocked by: 06

## Question

Given the check contract from the Lab lifecycle ticket, what must a Lab pass before it is shown to the Learner? Candidate: a self-test command that, per Lab, runs `setup.sh` in a fresh sandbox and expects `check.sh` to fail with no check error; applies `solution.md` and expects every criterion to pass; and validates `lab.yaml` against a schema. Decide: how `solution.md` is made machine-applicable (a files folder, a patch, or a script), whether self-test runs on demand or blocks startup, and how a failing Lab is hidden or flagged in the app.

## Answer

Settled with the Learner on 2026-12-12. **Solution** was added to `GLOSSARY.md` as a term for Labs only, separate from Model answer. No ADR was written, because all of this is cheap to reverse.

**Solution format**
- Each Lab has a `solution/` folder whose files are laid over `/lab`, plus an optional `solution.sh` that runs afterwards for steps that aren't file edits (for example `docker network connect` or restarting a container in a Break-and-fix Lab).
- `solution.md` stays as the prose explanation shown on Give up.

**What self-test asserts** (in a fresh sandbox; steps 1-5 decide pass or fail, step 6 only warns)
1. `lab.yaml` passes the schema, and every `editorFiles` entry exists after setup.
2. `setup.sh` exits 0 within its timeout.
3. `check.sh` on the untouched state: no check error, every line fits `{id, title, pass, message?, file?, line?}`, and at least one criterion fails.
4. Apply the Solution, then run check: every criterion passes, with the same set of criterion ids as step 3.
5. Run check a second time on the solved state: it still passes, so the check leaves no state behind.
6. Run the backend linters on the Solution files: warnings are recorded, not failures.

**When it runs**
- On demand through a CLI such as `npm run lab:test [lab-id]`. Passing it is the definition of done when Claude drafts or edits a Lab.
- App startup does not run self-test. It only validates the schema of every `lab.yaml` and recomputes content hashes.

**Results and visibility**
- Each Lab folder has a committed `selftest.json` that holds `{passed, ranAt, contentHash, warnings}`. `contentHash` covers every file in the Lab folder, plus `tracks/docker/example-app/` when `exampleApp: true`.
- A Lab is **verified** only if a passing result exists and its hash matches the current content.
- An unverified Lab (failed, never run, stale, or failing schema validation) is hidden everywhere: in the learning path, Next up and the Review list. It does not count toward completing a Level. The startup log names it and gives the reason.
- Interview Questions get a structural check at startup only: at least one Key point, a non-empty Model answer, a valid Track and Level, and any linked Lab file exists. Questions that fail are hidden the same way. They have no `selftest.json`.

**When Labs change after use**
- The Attempts of a hidden Lab are kept and reappear once it verifies again.
- Past results stand: a Passed Attempt stays Passed after the Lab changes, and nothing is re-graded.
- An Active Attempt continues on the current content. A rebuild uses the new `files/` and `setup.sh`, then restores the Learner's saved files over them. Reset is the way out if they clash.
- A Level's completion is recalculated from the Labs visible now, so a newly verified Lab can make a completed Level incomplete again.
