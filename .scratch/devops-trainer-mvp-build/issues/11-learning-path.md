# 11: Docker Track learning path

**What to build:** The Learner sees the Docker Track with its Levels in order, a Next up pointer, each Lab's status and stats, and which Levels are complete.

Source: [the MVP spec](../../devops-trainer-mvp/spec.md).

**Blocked by:** 10 (Hide unverified Labs)

**Status:** done

- [x] The Track page lists Beginner, Intermediate and Senior with their visible Labs in content order; nothing is locked
- [x] Each Lab shows passed or not, its number of Attempts, and its best time, all derived from raw Attempts and never stored
- [x] Next up is the first visible Lab not yet passed, in Level order and then content order
- [x] A Level is complete when every visible Lab in it has been passed at least once; it is recalculated as Labs appear
- [x] Passed stays passed: a later Gave up does not undo it
- [x] API tests cover: Next up advances on pass, passed-stays-passed, and a newly verified Lab makes a completed Level incomplete again

## Comments

**2026-12-13, Claude:** Done.
- Content order lives in a new `tracks/<track>/track.yaml` (`title`, then `labs`: Lab ids in order). It is outside the Lab folders, so reordering Labs does not change their hashes or make them need self-test again. `tracks/docker/track.yaml` already lists all 9 syllabus ids; ids of Labs not written yet are ignored. A visible Lab missing from the list goes last in its Level, by id, with a startup warning. A missing or invalid `track.yaml` falls back to the folder name and id order.
- API: `GET /api/tracks` and `GET /api/tracks/:id` (Levels in order with their visible Labs, each with passed, Attempt count and best time; Level `complete`; `nextUp`). This replaces `/api/next-up`; the Lab page's Next up link after a pass now comes from its Track.
- Stats come from one query over the `attempts` table on each request. Passed means any Attempt ever reached Passed. Best time is the lowest active time among Passed Attempts.
- My call: a Level with no visible Labs is not complete.
- Web: Home lists Tracks; `/tracks/:id` is the Track page; the Lab page's back link goes to its Track.
- Tests: `server/path.test.ts` (content order, stats, passed stays passed, Next up advancing, a newly verified Lab making a completed Level incomplete); the real pass through Check stays in `attempts.test.ts`.
