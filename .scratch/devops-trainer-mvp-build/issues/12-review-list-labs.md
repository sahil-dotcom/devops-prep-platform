# 12: Review list for Labs

**What to build:** The Learner sees a Review list of weak spots among Labs, and items leave it as they improve.

Source: [the MVP spec](../../devops-trainer-mvp/spec.md).

**Blocked by:** 07 (Hints, Give up and new Attempts), 11 (Docker Track learning path)

**Status:** done

- [x] A Lab is on the Review list when it was given up and not passed since, or passed only with hints
- [x] An item clears when a later Attempt passes without hints
- [x] Hidden Labs never appear on it
- [x] The list is derived, never stored
- [x] API tests cover each way onto and off the list

## Comments

**2026-12-13, Claude:** Done.
- Derived in `attempts.stats()` from the `attempts` table on each request. A Lab is on the list as `gave-up` when its latest Gave up Attempt has no Passed Attempt after it, else as `hints` when it has passes and none of them used zero hints. So one later pass without hints clears either reason. "Later" means a higher Attempt id: Attempts on a Lab run one after another.
- When both reasons apply (passed with hints, then gave up), it shows as `gave-up`.
- Served as `review: [{id, title, reason}]` on `GET /api/tracks/:id`, in path order. It is built only from visible Labs, so hidden ones never appear. Each Lab in `levels` also carries `review` (the reason or null).
- Web: a Review list section on the Track page, under Next up.
- Tests: `server/path.test.ts`, "the Review list: each way onto it and off it, visible Labs only".
- For ticket 14: the Interview Question entries need to join this same `review` array.
